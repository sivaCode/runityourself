# Shared by install.sh, verify.sh and uninstall.sh (sourced, not run). Part 5 uses part 4's, as verified
# on 1 Dec 2026; part 5 installs only the 3B by default (MODELS=3b), the 8B stays available with MODELS="3b 8b".
# Pinned versions, the paths the LM Studio installer touches, and the record of how this Mac was found (.state/),
# saved once, before anything is installed, so uninstall.sh can put the Mac back from .state/ alone.
HERE="${HERE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
STATE_DIR="$HERE/.state"
STATE="$STATE_DIR/before.env"

LLMSTER_VERSION="0.1.2-1"               # APP_VERSION in https://lmstudio.ai/install.sh, read 1 Dec 2026 (part 3: 0.1.1-2)
INSTALLER_URL="https://lmstudio.ai/install.sh"
# The GGUF engine. llmster 0.1.2-1 bundles llama.cpp 2.83.0, then downloads and selects the newest pack on its own a
# few minutes after `lms daemon up` (2.84.0 on 1 Dec 2026). install.sh fetches and selects this one, so every run
# uses the engine the scoreboard was measured on.
LLAMA_RUNTIME="2.84.0"
LLAMA_ALIAS="llama.cpp-mac-arm64-apple-metal-advsimd@$LLAMA_RUNTIME"
# The course model (IBM Granite 4.1 3B, Apache 2.0), GGUF Q4_K_M from LM Studio's catalog
MODEL_GET="ibm/granite-4.1-3b"           # lmstudio-community/granite-4.1-3b-GGUF, Q4_K_M
MODEL_KEY="ibm/granite-4.1-3b"           # the key `lms ls` shows, and the id /v1/models returns
MODEL_DIR="lmstudio-community/granite-4.1-3b-GGUF"   # its folder under ~/.lmstudio/models
MODEL_GB="2.10"                          # granite-4.1-3b-Q4_K_M.gguf, 2,099,501,664 bytes
# The second model, above the docs' 7B line (IBM Granite 4.1 8B, Apache 2.0), GGUF Q4_K_M
MODEL2_GET="ibm/granite-4.1-8b"
MODEL2_KEY="ibm/granite-4.1-8b"
MODEL2_DIR="lmstudio-community/granite-4.1-8b-GGUF"
MODEL2_GB="5.35"                         # granite-4.1-8b-Q4_K_M.gguf, 5,347,914,400 bytes
PORT=1234                                # lms's default server port (DEFAULT_SERVER_PORT)
API="http://localhost:$PORT/v1"
VENV="$HERE/.venv"                       # the Python environment for the openai client, inside this folder
OPENAI_VERSION="3.57.0"                  # pinned in requirements.txt (as part 3; needs Python 3.10 or newer)
JSONSCHEMA_VERSION="4.26.0"              # pinned in requirements.txt (PyPI, read 1 Dec 2026)
LMS_HOME="$HOME/.lmstudio"
LMS="$LMS_HOME/bin/lms"
POINTER="$HOME/.lmstudio-home-pointer"
CACHE_HOME="$HOME/.cache/lm-studio"      # the installer's other possible home
PROFILES=(.zshrc .zprofile .zshenv .zlogin .bashrc .bash_profile .profile .config/fish/config.fish)
WIFI_DEV="${WIFI_DEV:-en1}"
FLOOR_GB=10                              # free space the scripts always leave on the Mac after installing
NEED_BUNDLE_GB=4                         # llmster unpacked: 3.8-4.0 GB (0.1.1-2)
NEED_MODEL_GB=3                          # the 3B: 2.1 GB, plus room for its .part file
NEED_MODEL2_GB=6                         # the 8B: 5.35 GB, plus room for its .part file
NEED_VENV_GB=1                           # the venv: well under 1 GB

# pip: no cache (your ~/Library/Caches/pip is left as it was), no "new pip" notice, and only this venv's packages
export PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1 PIP_NO_INPUT=1
unset PYTHONPATH PYTHONHOME PYTHONSTARTUP

limit() { local s="$1"; shift; perl -e 'alarm shift; exec @ARGV' -- "$s" "$@"; }   # macOS has no `timeout`
now() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }
since() { perl -MTime::HiRes=time -e 'printf "%.1f", time - $ARGV[0]' "$1"; }   # seconds since $(now) was $1
free_gb() { df -k "$HOME" | awk 'NR==2 {printf "%d", $4 * 1024 / 1e9}'; }
mask() { sed -l -e "s#$HOME#~#g"; }      # never print the home path (it holds the account name)

# A Python new enough for the current openai client (3.10+): the newest python3.1x on PATH or in Homebrew.
# macOS's own python3 is 3.9, too old (pip would quietly fall back to an old openai).
find_python() {
  local v p
  for v in 3.14 3.13 3.12 3.11 3.10; do
    for p in "$(command -v "python$v" 2>/dev/null)" "/opt/homebrew/bin/python$v" "/usr/local/bin/python$v"; do
      [[ -n "$p" && -x "$p" ]] && { echo "$p"; return 0; }
    done
  done
  return 1
}

# The PATH block lms adds to a shell profile. Two forms seen on the test Mac:
#   llmster's installer (19 Nov 2026):  "\n# Added by LM Studio CLI tool (lms)\nexport PATH=\"$PATH:<home>/.lmstudio/bin\"\n"
#   the desktop app's lms (17 Nov 2026): "# Added by LM Studio CLI (lms)" … "# End of LM Studio CLI section"
path_block_count() { if [[ -f "$1" ]]; then grep -c -E '^# Added by LM Studio CLI( tool)? \(lms\)' "$1" || true; else echo 0; fi; }
# lms output read whole, then matched (grep -q in a pipe can end lms early: SIGPIPE + pipefail = a false "no")
has_key() { local j; j="$("$LMS" ls --json 2>/dev/null)" || return 1; [[ "$j" == *"\"modelKey\":\"$1\""* ]]; }
has_model() { has_key "$MODEL_KEY" && [[ -d "$LMS_HOME/models/$MODEL_DIR" ]]; }
has_model2() { has_key "$MODEL2_KEY" && [[ -d "$LMS_HOME/models/$MODEL2_DIR" ]]; }
daemon_running() { local s; s="$(limit 30 "$LMS" daemon status 2>&1)" || return 1; [[ "$s" == *[Rr]unning* && "$s" != *"not running"* ]]; }
server_running() { local s; s="$(limit 30 "$LMS" server status 2>&1 < /dev/null)" || return 1; [[ "$s" == *"is running"* ]]; }
# The engine lists its runtimes some seconds after `lms daemon up` ("No runtimes found." before: 21 Nov 2026)
runtimes() { limit 60 "$LMS" runtime ls 2>/dev/null < /dev/null; }
runtimes_ready() {
  local r i
  for i in $(seq 1 30); do
    r="$(runtimes)"; [[ "$r" == *llama.cpp*GGUF* ]] && return 0; sleep 2
  done
  return 1
}
selected_gguf() { runtimes | awk '/GGUF/ && /✓/ {print $1; exit}'; }   # the llama.cpp pack marked SELECTED
strip_path_block() {   # remove the block(s) from file $1 in place, and the blank line the installer put before it
  /usr/bin/perl -0777 -i -pe '
    s{(\A|\n)\n?# Added by LM Studio CLI tool \(lms\)\nexport PATH="[^"\n]*\.lmstudio/bin[^"\n]*"(?:\n|\z)}{$1}g;
    s{(\A|\n)\n?# Added by LM Studio CLI \(lms\)\n.*?# End of LM Studio CLI section(?:\n|\z)}{$1}gs;' "$1"
}

lms_running() { pgrep -x llmster >/dev/null 2>&1 || pgrep -f "$LMS_HOME/" >/dev/null 2>&1; }
# Who listens on the server port (address:port per line); lsof only reads, it changes nothing
port_listeners() { lsof -nP -iTCP:"$PORT" -sTCP:LISTEN 2>/dev/null | awk 'NR>1 {print $9}' | sort -u; }

save_state() {
  mkdir -p "$STATE_DIR/profiles"; chmod 700 "$STATE_DIR"
  [[ -f "$STATE" ]] && return 0
  local f key
  {
    [[ -e "$LMS_HOME" ]]   && echo "LMS_HOME_EXISTED=yes" || echo "LMS_HOME_EXISTED=no"
    [[ -e "$POINTER" ]]    && echo "POINTER_EXISTED=yes"  || echo "POINTER_EXISTED=no"
    [[ -e "$CACHE_HOME" ]] && echo "CACHE_HOME_EXISTED=yes" || echo "CACHE_HOME_EXISTED=no"
    [[ -d "$HOME/.cache" ]] && echo "DOT_CACHE_EXISTED=yes" || echo "DOT_CACHE_EXISTED=no"
    [[ -e "$VENV" ]] && echo "VENV_EXISTED=yes" || echo "VENV_EXISTED=no"
    [[ -e "$HERE/runs" ]] && echo "RUNS_EXISTED=yes" || echo "RUNS_EXISTED=no"
    [[ -e "$HOME/.python_history" ]] && echo "PY_HISTORY_EXISTED=yes" || echo "PY_HISTORY_EXISTED=no"
    for f in "${PROFILES[@]}"; do
      key="PROFILE_$(echo "$f" | tr -c 'A-Za-z0-9\n' '_')"
      if [[ -f "$HOME/$f" ]]; then
        echo "$key=$(shasum -a 256 "$HOME/$f" | awk '{print $1}')"
        cp -p "$HOME/$f" "$STATE_DIR/profiles/$(basename "$f")"
      else
        echo "$key=absent"
      fi
    done
    echo "LAUNCH_AGENTS=\"$(ls "$HOME/Library/LaunchAgents" 2>/dev/null | tr '\n' ' ')\""
    echo "WIFI_WAS=\"$(networksetup -getairportpower "$WIFI_DEV" 2>/dev/null | awk '{print $NF}')\""
  } > "$STATE.tmp"
  chmod 600 "$STATE.tmp" "$STATE_DIR"/profiles/* 2>/dev/null || true
  mv "$STATE.tmp" "$STATE"
}
