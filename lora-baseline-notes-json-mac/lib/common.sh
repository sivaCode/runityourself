# Shared by install.sh, verify.sh and uninstall.sh (sourced, not run).
# Pinned versions, the paths install.sh touches, and the record of how this Mac was found (.state/), saved once,
# before anything is installed, so uninstall.sh can put the Mac back from .state/ alone.
HERE="${HERE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
STATE_DIR="$HERE/.state"
STATE="$STATE_DIR/before.env"

MLX_LM_VERSION="0.32.2"                  # PyPI and GitHub release of 16 Oct 2026 (read 7 Dec 2026)
MLX_VERSION="0.32.5"                     # what mlx-lm 0.32.2 takes today (PyPI, 25 Nov 2026); pinned so later videos match
MODEL="mlx-community/Qwen3-1.7B-bf16"    # Apache 2.0, not gated: no Hugging Face account
MODEL_REVISION="9cd6692855d3e06772228e9a962b2606359b2d24"   # the commit of 28 Apr 2025 (Hugging Face API, 7 Dec 2026)
MODEL_BYTES=3457093178                   # the 11 files as downloaded on 7 Dec 2026 (model.safetensors: 3,441,185,437)
DEFAULT_MODEL_DIR="models--mlx-community--Llama-3.2-3B-Instruct-4bit"   # what mlx_lm.generate fetches without --model
VENV="$HERE/.venv"                       # the Python environment, inside this folder
HF_HUB="${HF_HUB_CACHE:-${HF_HOME:-$HOME/.cache/huggingface}/hub}"      # where huggingface_hub keeps models
MODEL_DIR="$HF_HUB/models--${MODEL//\//--}"
LOCK_DIR="$HF_HUB/.locks/models--${MODEL//\//--}"
FLOOR_GB=20                              # free space the scripts always leave on the Mac after installing
NEED_MODEL_GB=4                          # 3.45 GB of weights, plus room
NEED_VENV_GB=2                           # mlx, mlx-lm and the training extras (datasets, pyarrow, pandas)

# pip: no cache (your ~/Library/Caches/pip is left as it was), no "new pip" notice; only this venv's packages.
# Hugging Face: no telemetry, no "Xet" notice.
export PIP_NO_CACHE_DIR=1 PIP_DISABLE_PIP_VERSION_CHECK=1 PIP_NO_INPUT=1 HF_HUB_DISABLE_TELEMETRY=1
unset PYTHONPATH PYTHONHOME PYTHONSTARTUP

limit() { local s="$1"; shift; perl -e 'alarm shift; exec @ARGV' -- "$s" "$@"; }   # macOS has no `timeout`
now() { perl -MTime::HiRes=time -e 'printf "%.3f", time'; }
since() { perl -MTime::HiRes=time -e 'printf "%.1f", time - $ARGV[0]' "$1"; }   # seconds since $(now) was $1
free_gb() { df -k "$HOME" | awk 'NR==2 {printf "%d", $4 * 1024 / 1e9}'; }
mask() { sed -l -e "s#$HOME#~#g"; }      # never print the home path (it holds the account name)
gb() { awk -v b="$1" 'BEGIN {printf "%.2f", b / 1e9}'; }

# A Python new enough for mlx-lm 0.32 (3.11+), native arm64: the newest python3.1x on PATH or in Homebrew.
# macOS's own python3 is 3.9, too old.
find_python() {
  local v p
  for v in 3.14 3.13 3.12 3.11; do
    for p in "$(command -v "python$v" 2>/dev/null)" "/opt/homebrew/bin/python$v" "/usr/local/bin/python$v"; do
      [[ -n "$p" && -x "$p" ]] || continue
      [[ "$("$p" -c 'import platform; print(platform.machine())' 2>/dev/null)" == arm64 ]] && { echo "$p"; return 0; }
    done
  done
  return 1
}

# The model is complete when the pinned commit's snapshot has the weights and refs/main names that commit
model_ready() {
  [[ -f "$MODEL_DIR/snapshots/$MODEL_REVISION/model.safetensors" && -f "$MODEL_DIR/snapshots/$MODEL_REVISION/config.json" ]]
}
model_bytes() { [[ -d "$MODEL_DIR/blobs" ]] && find "$MODEL_DIR/blobs" -type f ! -name '*.incomplete' -exec stat -f %z {} + 2>/dev/null | awk '{s += $1} END {printf "%d", s}' || echo 0; }
partial_bytes() { [[ -d "$MODEL_DIR/blobs" ]] && find "$MODEL_DIR/blobs" -type f -name '*.incomplete' -exec stat -f %z {} + 2>/dev/null | awk '{s += $1} END {printf "%d", s}' || echo 0; }
# A Python of this folder still running (a generation or a download left behind): started by its venv path, or a
# Python whose working folder or open files are in this folder (`python baseline.py` after activating shows no path)
ours_pids() {
  local p here_p; here_p="$(cd "$HERE" && pwd -P)"
  {
    pgrep -f "$VENV/bin/" 2>/dev/null
    for p in $(pgrep -i python 2>/dev/null); do
      lsof -p "$p" -Fn 2>/dev/null | awk -v h="n$here_p" -v l="n$HERE" \
        '$0 == h || $0 == l || index($0, h "/") == 1 || index($0, l "/") == 1 {f = 1} END {exit !f}' && echo "$p"
    done
  } | sort -u
}
ours_running() { [[ -n "$(ours_pids)" ]]; }

save_state() {
  mkdir -p "$STATE_DIR"; chmod 700 "$STATE_DIR"
  [[ -f "$STATE" ]] && return 0
  {
    [[ -e "$MODEL_DIR" ]] && echo "MODEL_EXISTED=yes" || echo "MODEL_EXISTED=no"
    [[ -e "$LOCK_DIR" ]] && echo "LOCK_EXISTED=yes" || echo "LOCK_EXISTED=no"
    [[ -e "$HF_HUB/$DEFAULT_MODEL_DIR" ]] && echo "DEFAULT_MODEL_EXISTED=yes" || echo "DEFAULT_MODEL_EXISTED=no"
    [[ -d "$HF_HUB" ]] && echo "HF_HUB_EXISTED=yes" || echo "HF_HUB_EXISTED=no"
    [[ -d "$HF_HUB/.locks" ]] && echo "HF_LOCKS_EXISTED=yes" || echo "HF_LOCKS_EXISTED=no"
    [[ -d "${HF_HOME:-$HOME/.cache/huggingface}" ]] && echo "HF_HOME_EXISTED=yes" || echo "HF_HOME_EXISTED=no"
    [[ -d "${HF_HOME:-$HOME/.cache/huggingface}/xet" ]] && echo "XET_EXISTED=yes" || echo "XET_EXISTED=no"
    [[ -d "$HOME/.cache" ]] && echo "DOT_CACHE_EXISTED=yes" || echo "DOT_CACHE_EXISTED=no"
    [[ -e "$VENV" ]] && echo "VENV_EXISTED=yes" || echo "VENV_EXISTED=no"
    [[ -e "$HERE/runs" ]] && echo "RUNS_EXISTED=yes" || echo "RUNS_EXISTED=no"
    [[ -e "$HOME/.python_history" ]] && echo "PY_HISTORY_EXISTED=yes" || echo "PY_HISTORY_EXISTED=no"
    echo "LAUNCH_AGENTS=\"$(ls "$HOME/Library/LaunchAgents" 2>/dev/null | tr '\n' ' ')\""
  } > "$STATE.tmp"
  chmod 600 "$STATE.tmp"
  mv "$STATE.tmp" "$STATE"
}
