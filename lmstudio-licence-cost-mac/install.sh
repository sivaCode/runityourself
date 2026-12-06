#!/bin/bash
# LM Studio from the terminal, part 5: what the course's job costs, and what LM Studio's licence allows.
# Puts the Mac where part 4 ended (nothing new): llmster (LM Studio's headless engine) and the lms CLI with the
# official installer, IBM Granite 4.1 3B (the course model) as GGUF, a Python environment in this folder (.venv) with
# the official OpenAI client and jsonschema pinned in requirements.txt, and LM Studio's local server on localhost:1234
# only. cost.py then runs part 4's invoice job and prices its token counts.
# Idempotent: run it again and it skips what is done.
#   ./install.sh                          everything (the 3B only: 2.1 GB)
#   MODELS="3b 8b" ./install.sh           also Granite 4.1 8B, part 4's second model (5.35 GB more)
#   PARTS="engine model" ./install.sh     only the engine and the models (no venv, server not started)
# What it changes on your Mac (./uninstall.sh puts all of it back):
#   ~/.lmstudio/                  llmster 0.1.2-1 (about 4 GB), the lms CLI (bin/lms), the models (models/, 2.1 GB)
#   ~/.lmstudio-home-pointer      a one-line file naming that folder
#   ~/.zshrc                      two lines that add ~/.lmstudio/bin to your PATH (the file is created if missing)
#   ./.venv/                      Python 3.10+ venv with openai 3.57.0 and jsonschema 4.26.0; pip's cache isn't used
#   ./runs/                       made by cost.py: one .jsonl log per run (every request's token counts)
# It needs a Python 3.10 or newer (macOS's own python3 is 3.9): e.g. Homebrew's python@3.14. It installs none.
# No account, no login, no API key, no desktop app, no login item or background service: the engine and the server
# run until you stop them (`lms server stop`, `lms daemon down`) or log out. The server listens on 127.0.0.1 only.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/state.sh"
PARTS="${PARTS:-engine model venv server}"
MODELS="${MODELS:-3b}"
REQS="${REQS:-all}"              # all = requirements.txt; part3 = only the lines above "# part 4" (openai, no jsonschema)
want() { [[ " $PARTS " == *" $1 "* ]]; }
want_model() { [[ " $MODELS " == *" $1 "* ]]; }
stop() { echo "STOP: $*" >&2; exit 1; }

# 1. This Mac can run it (Apple silicon, macOS 14 or newer), a new enough Python, and the room
[[ "$(uname -s)" == Darwin ]] || stop "this script is for macOS"
[[ "$(uname -m)" == arm64 ]] || stop "this terminal reports $(uname -m), not arm64 (Rosetta?): open a native terminal"
major="$(sw_vers -productVersion | cut -d. -f1)"
(( major >= 14 )) || stop "macOS $(sw_vers -productVersion): llmster needs macOS 14 or newer"
for app in "/Applications/LM Studio.app" "$HOME/Applications/LM Studio.app"; do
  [[ -d "$app" ]] && stop "the LM Studio desktop app is installed; lms would pair with it. Not touched"
done
# lms reads LMS_SERVER_HOST when no --bind is given: anything but localhost would open the server to the network
case "${LMS_SERVER_HOST:-}" in ""|127.0.0.1|localhost) ;; *) stop "LMS_SERVER_HOST is set to '$LMS_SERVER_HOST': unset it (the server stays on localhost)";; esac
if want venv; then
  PY="$(find_python)" || stop "no Python 3.10 or newer found (macOS's python3 is $(/usr/bin/python3 --version 2>&1 | awk '{print $2}'), too old for openai $OPENAI_VERSION). Install one, e.g. brew install python@3.14, then run this again"
fi

save_state                       # how the Mac was found, once (.state/before.env)
source "$STATE"
if [[ "$LMS_HOME_EXISTED" == yes && ! -f "$STATE_DIR/ours" ]]; then
  stop "~/.lmstudio was already there before this script ran; it is left alone (remove it yourself or use it as is)"
fi
touch "$STATE_DIR/ours"

need=0
[[ -x "$LMS_HOME/llmster/$LLMSTER_VERSION/llmster" ]] || need=$((need + NEED_BUNDLE_GB))
if want model; then
  if [[ -x "$LMS" ]] && daemon_running; then
    want_model 3b && { has_model || need=$((need + NEED_MODEL_GB)); }
    want_model 8b && { has_model2 || need=$((need + NEED_MODEL2_GB)); }
  else
    want_model 3b && need=$((need + NEED_MODEL_GB))
    want_model 8b && need=$((need + NEED_MODEL2_GB))
  fi
fi
want venv && [[ ! -x "$VENV/bin/python" ]] && need=$((need + NEED_VENV_GB))
free="$(free_gb)"
(( need == 0 || free >= FLOOR_GB + need )) ||
  stop "$free GB free; this needs $need GB and keeps $FLOOR_GB GB free, so free up $((FLOOR_GB + need - free)) GB first"

# 2. llmster and lms, with the official installer (the version it installs is checked first)
if [[ -x "$LMS_HOME/llmster/$LLMSTER_VERSION/llmster" && -x "$LMS" ]]; then
  echo "llmster $LLMSTER_VERSION already installed"
else
  tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
  limit 120 curl -fsSL "$INSTALLER_URL" -o "$tmp/install.sh" || stop "could not download $INSTALLER_URL"
  got="$(sed -n 's/^APP_VERSION="\(.*\)"$/\1/p' "$tmp/install.sh")"
  [[ -n "$got" ]] || stop "the installer has no APP_VERSION line any more: check https://lmstudio.ai/install.sh before using it"
  if [[ "$got" != "$LLMSTER_VERSION" ]]; then
    # Stay on the tested llmster: the same official installer, with only its APP_VERSION line set to the pinned
    # version. It still downloads from llmster.lmstudio.ai and checks the bundle's SHA-512 from there.
    echo "the installer now gives llmster $got; installing the tested $LLMSTER_VERSION (to move up, change LLMSTER_VERSION in lib/state.sh)"
    /usr/bin/sed -i '' "s/^APP_VERSION=\".*\"\$/APP_VERSION=\"$LLMSTER_VERSION\"/" "$tmp/install.sh"
    [[ "$(sed -n 's/^APP_VERSION="\(.*\)"$/\1/p' "$tmp/install.sh")" == "$LLMSTER_VERSION" ]] ||
      stop "could not pin the installer to llmster $LLMSTER_VERSION"
    limit 30 curl -fsS -r 0-0 -o /dev/null "https://llmster.lmstudio.ai/download/$LLMSTER_VERSION-darwin-arm64.full.tar.gz" ||
      stop "LM Studio no longer serves llmster $LLMSTER_VERSION: read the release notes, then update LLMSTER_VERSION in lib/state.sh"
  fi
  t0="$(now)"
  # the installer prints the home path twice and redraws a progress bar; it is shown as ~, the bar as its last line
  limit 1200 sh "$tmp/install.sh" 2>&1 | tr '\r' '\n' | grep -v -E '^#* *[0-9.]+%$' | mask || stop "the LM Studio installer failed"
  echo "installer: $(since "$t0") s"
fi
[[ -x "$LMS" ]] || stop "lms is not at ~/.lmstudio/bin/lms after the install"
(( $(path_block_count "$HOME/.zshrc") >= 1 )) || echo "note: no PATH block in ~/.zshrc; add: export PATH=\"\$HOME/.lmstudio/bin:\$PATH\""

# 3. The engine (in this session only: no login item, no launchd service), and its llama.cpp runtime
limit 120 "$LMS" daemon up 2>&1 | mask || stop "lms daemon up failed"
daemon_running || stop "the llmster daemon did not start"
t0="$(now)"
runtimes_ready || stop "lms runtime ls doesn't list the llama.cpp (GGUF) runtime after 60 s: $(runtimes | tr '\n' ' ')"
echo "runtimes ready ($(since "$t0") s)"
# the tested llama.cpp pack, fetched and selected (the engine would otherwise move to a newer one by itself)
if [[ "$(selected_gguf)" != "$LLAMA_ALIAS" ]]; then
  t0="$(now)"
  limit 600 "$LMS" runtime get "llama.cpp@$LLAMA_RUNTIME" -y < /dev/null > "$STATE_DIR/runtime.log" 2>&1 ||
    stop "could not get the llama.cpp runtime $LLAMA_RUNTIME: $(tail -n 1 "$STATE_DIR/runtime.log" | mask)"
  limit 60 "$LMS" runtime select "$LLAMA_ALIAS" < /dev/null 2>&1 | mask || stop "could not select $LLAMA_ALIAS"
  echo "llama.cpp runtime $LLAMA_RUNTIME fetched and selected ($(since "$t0") s)"
fi
[[ "$(selected_gguf)" == "$LLAMA_ALIAS" ]] || stop "the selected GGUF runtime is '$(selected_gguf)', not $LLAMA_ALIAS"
runtimes | sed 's/^/  /'

# 4. The models. The engine does the download (it carries on if lms is stopped, and a second `lms get` joins it).
#    lms redraws its progress bar ten times a second, so its output goes to .state/get.log and this prints one line a
#    minute. A download with no progress for 5 minutes, or over 2 hours, is retried once (lms's downloader ran at
#    0.45-1 MB/s on 19 Nov 2026 and at 42-54 MB/s on 21 Nov 2026, same file, same Mac).
get_model() {   # $1 lms get name, $2 size in GB (for the progress line), $3 the has_* check
  local log="$STATE_DIR/get.log" pid last=-1 size same=0 i=0
  "$LMS" get "$1" -y < /dev/null > "$log" 2>&1 & pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    sleep 5; i=$((i + 5))
    (( i % 60 == 0 )) || continue
    size="$(find "$LMS_HOME/models" -name 'downloading_*.part' -exec stat -f %z {} \; 2>/dev/null | awk '{s += $1} END {printf "%d", s}')"
    echo "  downloading: $(echo "scale=2; $size / 1000000000" | bc) GB of $2 GB ($((i / 60)) min)"
    if [[ "$size" == "$last" ]]; then same=$((same + 1)); else same=0; fi; last="$size"
    if (( same >= 5 )); then echo "  no progress for 5 minutes"; kill "$pid" 2>/dev/null; break; fi
    if (( i >= 7200 )); then echo "  still downloading after 2 hours"; kill "$pid" 2>/dev/null; break; fi
  done
  wait "$pid" 2>/dev/null
  tr '\r' '\n' < "$log" | grep -E 'To download: .*\[GGUF\]' | tail -n 1 | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/^ *└─ */  /' || true
  # the engine lists a finished download a moment after lms exits (1 Dec 2026: a check right away said "missing")
  for i in $(seq 1 15); do "$3" && return 0; sleep 2; done
  return 1
}
fetch() {       # $1 lms get name, $2 key, $3 size in GB, $4 the has_* check
  if "$4"; then
    echo "model $2 already downloaded"; return 0
  fi
  local t0 try=1 why; t0="$(now)"
  echo "downloading $2 (GGUF, $3 GB): lms get $1 -y"
  # lms can give up ("Download failed: aborted") while the engine keeps the download going and resumes it: asking
  # again joins it ("This download is already in progress"; seen 1 Dec 2026). Only the last try restarts the engine.
  until get_model "$1" "$3" "$4"; do
    why="$(tr '\r' '\n' < "$STATE_DIR/get.log" | grep -E 'Error|failed' | tail -n 1 | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g' | mask)"
    try=$((try + 1))
    (( try <= 4 )) || stop "the download of $2 failed 4 times (last: ${why:-no message})"
    echo "the download stopped (${why:-no message}); asking again, try $try of 4"
    if (( try == 4 )); then
      echo "restarting the engine first"
      limit 60 "$LMS" daemon down >/dev/null 2>&1 || true
      limit 120 "$LMS" daemon up >/dev/null 2>&1 || stop "the llmster daemon did not restart"
    fi
    sleep 5
  done
  echo "model download $2: $(since "$t0") s$( (( try > 1 )) && echo " ($try tries)")"
}
if want model; then
  want_model 3b && fetch "$MODEL_GET" "$MODEL_KEY" "$MODEL_GB" has_model
  want_model 8b && fetch "$MODEL2_GET" "$MODEL2_KEY" "$MODEL2_GB" has_model2
fi

# 5. The Python environment, in this folder: the official OpenAI client and jsonschema, pinned, from wheels only
if want venv; then
  t0="$(now)"
  reqs="$HERE/requirements.txt"
  if [[ "$REQS" == part3 ]]; then
    reqs="$STATE_DIR/requirements-part3.txt"; sed '/^# part 4/,$d' "$HERE/requirements.txt" > "$reqs"
    check="import openai, sys; sys.exit(openai.__version__ != '$OPENAI_VERSION')"
  else
    check="import openai, sys; from importlib.metadata import version; sys.exit(openai.__version__ != '$OPENAI_VERSION' or version('jsonschema') != '$JSONSCHEMA_VERSION')"
  fi
  if [[ -x "$VENV/bin/python" ]] && "$VENV/bin/python" -c "$check" 2>/dev/null; then
    echo "venv already has the pinned packages ($("$VENV/bin/python" --version))"
  else
    [[ -x "$VENV/bin/python" ]] || limit 120 "$PY" -m venv "$VENV" || stop "$PY -m venv failed"
    limit 600 "$VENV/bin/python" -m pip install --quiet --only-binary=:all: -r "$reqs" 2>&1 | mask ||
      stop "pip install -r requirements.txt failed"
    "$VENV/bin/python" -c "$check" || stop "the venv doesn't have the pinned packages"
    echo "venv: $("$VENV/bin/python" --version), openai $OPENAI_VERSION$([[ "$REQS" == part3 ]] || echo ", jsonschema $JSONSCHEMA_VERSION") ($(since "$t0") s)"
  fi
fi

# 6. The local server, on localhost only (no --bind: lms's default is 127.0.0.1; never 0.0.0.0, never --cors)
if want server; then
  if server_running; then
    echo "server already running: $(limit 30 "$LMS" server status 2>&1 < /dev/null | tail -n 1)"
  else
    limit 60 "$LMS" server start --port "$PORT" 2>&1 < /dev/null | mask || stop "lms server start failed"
  fi
  for i in $(seq 1 15); do [[ -n "$(port_listeners)" ]] && break; sleep 1; done
  on="$(port_listeners | tr '\n' ' ')"
  [[ -n "$on" ]] || stop "nothing listens on port $PORT after lms server start"
  if [[ -n "$(port_listeners | grep -v -E '^(127\.0\.0\.1|\[::1\]):')" ]]; then
    limit 60 "$LMS" server stop > /dev/null 2>&1 < /dev/null || true
    stop "the server listened beyond this Mac ($on); stopped it"
  fi
  limit 30 curl -fsS "$API/models" > /dev/null || stop "$API/models doesn't answer"
  echo "server: $API (listening on $on)"
fi

echo "installed: llmster $LLMSTER_VERSION, lms ($("$LMS" --version 2>/dev/null | tr -d '\n')), parts: $PARTS, models: $MODELS"
echo "In a new terminal lms is on your PATH. In this one, run: export PATH=\"\$HOME/.lmstudio/bin:\$PATH\""
