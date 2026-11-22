#!/bin/bash
# LM Studio from the terminal, part 2: the same model as GGUF and as MLX. Installs llmster (LM Studio's headless
# engine) and the lms CLI with the official installer (part 1), starts the engine, checks it has both runtimes
# (llama.cpp for GGUF, MLX for Apple silicon), and downloads IBM Granite 4.1 3B in both formats.
# Idempotent: run it again and it skips what is done.
#   ./install.sh                  both models
#   MODELS=gguf ./install.sh      only the GGUF build (where part 1 ended)
# What it changes on your Mac (./uninstall.sh puts all of it back):
#   ~/.lmstudio/                  llmster 0.1.1-2 (about 4 GB), the lms CLI (bin/lms), the two models (models/, 4.2 GB)
#   ~/.lmstudio-home-pointer      a one-line file naming that folder
#   ~/.zshrc                      two lines that add ~/.lmstudio/bin to your PATH (the file is created if missing)
# No account, no login, no desktop app, no login item or background service: the engine runs until you stop it
# (`lms daemon down`) or log out.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/state.sh"
MODELS="${MODELS:-gguf mlx}"
stop() { echo "STOP: $*" >&2; exit 1; }

# 1. This Mac can run it (Apple silicon, macOS 14 or newer: MLX needs both) and has the room
[[ "$(uname -s)" == Darwin ]] || stop "this script is for macOS"
# A terminal running under Rosetta reports x86_64 and the installer would fetch the Intel build (no MLX)
[[ "$(uname -m)" == arm64 ]] || stop "this terminal reports $(uname -m), not arm64 (Rosetta?): open a native terminal"
major="$(sw_vers -productVersion | cut -d. -f1)"
(( major >= 14 )) || stop "macOS $(sw_vers -productVersion): llmster and MLX need macOS 14 or newer"
for app in "/Applications/LM Studio.app" "$HOME/Applications/LM Studio.app"; do
  [[ -d "$app" ]] && stop "the LM Studio desktop app is installed; lms would pair with it. Not touched"
done

save_state                       # how the Mac was found, once (.state/before.env)
source "$STATE"
if [[ "$LMS_HOME_EXISTED" == yes && ! -f "$STATE_DIR/ours" ]]; then
  stop "~/.lmstudio was already there before this script ran; it is left alone (remove it yourself or use it as is)"
fi
touch "$STATE_DIR/ours"

need=0
[[ -x "$LMS_HOME/llmster/$LLMSTER_VERSION/llmster" ]] || need=$((need + NEED_BUNDLE_GB))
if [[ -x "$LMS" ]] && daemon_running; then
  [[ " $MODELS " == *" gguf "* ]] && ! has_gguf && need=$((need + NEED_MODEL_GB))
  [[ " $MODELS " == *" mlx "* ]] && ! has_mlx && need=$((need + NEED_MODEL_GB))
else
  for m in $MODELS; do need=$((need + NEED_MODEL_GB)); done
fi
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
  [[ "$got" == "$LLMSTER_VERSION" ]] ||
    stop "the installer now gives llmster '$got', not $LLMSTER_VERSION (tested): check the release notes, then update LLMSTER_VERSION in lib/state.sh"
  t0="$(now)"
  # the installer prints the home path twice and redraws a progress bar; it is shown as ~, the bar as its last line
  limit 1200 sh "$tmp/install.sh" 2>&1 | tr '\r' '\n' | grep -v -E '^#* *[0-9.]+%$' | mask || stop "the LM Studio installer failed"
  echo "installer: $(since "$t0") s"
fi
[[ -x "$LMS" ]] || stop "lms is not at ~/.lmstudio/bin/lms after the install"
(( $(path_block_count "$HOME/.zshrc") >= 1 )) || echo "note: no PATH block in ~/.zshrc; add: export PATH=\"\$HOME/.lmstudio/bin:\$PATH\""

# 3. The engine (in this session only: no login item, no launchd service), and its two runtimes
limit 120 "$LMS" daemon up 2>&1 | mask || stop "lms daemon up failed"
daemon_running || stop "the llmster daemon did not start"
t0="$(now)"
runtimes_ready || stop "lms runtime ls doesn't list both runtimes (llama.cpp for GGUF, mlx-llm for MLX) after 60 s: $(runtimes | tr '\n' ' ')"
echo "runtimes ready ($(since "$t0") s):"; runtimes | sed 's/^/  /'

# 4. The models. The engine does the download (it carries on if lms is stopped, and a second `lms get` joins it).
#    lms redraws its progress bar ten times a second, so its output goes to .state/get.log and this prints one line a
#    minute. A download with no progress for 5 minutes, or over 2 hours, is retried once (lms's downloader ran at
#    0.45-1 MB/s on 19 Nov 2026 and at 42-47 MB/s on 21 Nov 2026, same file, same Mac).
get_model() {   # $1 what to `lms get`, $2 size in GB (for the progress line), $3 the check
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
  tr '\r' '\n' < "$log" | grep -E 'To download: .*\[(GGUF|MLX)\]' | tail -n 1 | sed 's/\x1b\[[0-9;?]*[A-Za-z]//g; s/^ *└─ */  /' || true
  "$3"
}
fetch() {       # $1 label, $2 what to `lms get`, $3 size, $4 the check
  if "$4"; then echo "model $1 already downloaded"; return 0; fi
  local t0; t0="$(now)"
  echo "downloading $1 ($3 GB): lms get $2 -y"
  if ! get_model "$2" "$3" "$4"; then
    echo "the download stopped; restarting the daemon and trying once more"
    limit 60 "$LMS" daemon down >/dev/null 2>&1 || true
    find "$LMS_HOME/models" -name 'downloading_*.part' -delete 2>/dev/null || true
    limit 120 "$LMS" daemon up >/dev/null 2>&1 || stop "the llmster daemon did not restart"
    get_model "$2" "$3" "$4" || true
    "$4" || stop "the $1 download failed twice"
  fi
  echo "$1 download: $(since "$t0") s"
}
for m in $MODELS; do
  case "$m" in
    gguf) fetch "GGUF ($GGUF_KEY)" "$GGUF_GET" "$GGUF_GB" has_gguf ;;
    mlx)  fetch "MLX ($MLX_KEY)" "$MLX_GET" "$MLX_GB" has_mlx ;;
    *)    stop "MODELS: '$m' is not gguf or mlx" ;;
  esac
done

# 5. The first MLX load sets the MLX engine's own Python up (in ~/.lmstudio/extensions/backends/vendor/), which takes
#    13-15 s, and on 21 Nov 2026 one first load in four failed ("Error loading model."; the server log: "Could not
#    find platform independent libraries") and the next one worked. So the first load happens here, retried.
if [[ " $MODELS " == *" mlx "* ]]; then
  ready=no
  for try in 1 2 3; do
    t0="$(now)"
    if limit 300 "$LMS" load "$MLX_KEY" -c "$CTX" --identifier riy-install-check -y > "$STATE_DIR/load.log" 2>&1 < /dev/null; then
      echo "MLX engine ready: first load $(since "$t0") s (try $try)"; ready=yes
      limit 60 "$LMS" unload riy-install-check > /dev/null 2>&1 < /dev/null || true
      break
    fi
    echo "MLX load try $try failed ($(tr '\r' '\n' < "$STATE_DIR/load.log" | grep -v -E 'Loading .*%' | grep . | tail -n 1 | mask)); trying again in 5 s"
    sleep 5
  done
  [[ "$ready" == yes ]] || stop "the MLX build doesn't load (3 tries); see ~/.lmstudio/server-logs"
fi

echo "installed: llmster $LLMSTER_VERSION, lms ($("$LMS" --version 2>/dev/null | tr -d '\n')), models: $MODELS"
echo "In a new terminal lms is on your PATH. In this one, run: export PATH=\"\$HOME/.lmstudio/bin:\$PATH\""
