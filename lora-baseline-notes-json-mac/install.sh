#!/bin/bash
# The baseline, from the playlist "LoRA fine-tuning on your Mac, in order". Installs mlx-lm (Apple's MLX team, MIT) in
# a Python environment inside this folder (.venv) and downloads the plain model the playlist starts from, Qwen3-1.7B (Apache 2.0, the MLX
# bf16 build, 3.45 GB) into your Hugging Face cache. Then `python baseline.py` scores it on the test notes.
# Idempotent: run it again and it skips what is done.
#   ./install.sh
# What it changes on your Mac (./uninstall.sh takes all of it away again):
#   ./.venv/                                   Python 3.11+ venv: mlx-lm 0.32.2 with its training extras, mlx 0.32.5,
#                                              every package pinned in requirements.txt; pip's cache isn't used
#   ~/.cache/huggingface/hub/models--mlx-community--Qwen3-1.7B-bf16   the model, at commit 9cd6692 (28 Apr 2025)
#   ./runs/                                    made by baseline.py: one .jsonl file per run, every reply kept
# It needs an Apple silicon Mac, macOS 14 or newer, and a Python 3.11 or newer (macOS's own python3 is 3.9): for
# example Homebrew's python@3.14. It installs no Python itself. No account, no login, no API key, no server, no login
# item or background service: the model runs only while a command runs.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/common.sh"
stop() { echo "STOP: $*" >&2; exit 1; }
T_START="$(now)"

# 1. This Mac can run it (Apple silicon, macOS 14 or newer), a new enough Python, and the room
[[ "$(uname -s)" == Darwin ]] || stop "this script is for macOS"
[[ "$(uname -m)" == arm64 ]] || stop "this terminal reports $(uname -m), not arm64 (Rosetta?): open a native terminal"
major="$(sw_vers -productVersion | cut -d. -f1)"
(( major >= 14 )) || stop "macOS $(sw_vers -productVersion): MLX needs macOS 14 or newer"
PY="$(find_python)" || stop "no native Python 3.11 or newer found (macOS's python3 is $(/usr/bin/python3 --version 2>&1 | awk '{print $2}'), too old for mlx-lm $MLX_LM_VERSION). Install one, e.g. brew install python@3.14, then run this again"

save_state                       # how the Mac was found, once (.state/before.env)
need=0
model_ready || need=$((need + NEED_MODEL_GB))
[[ -x "$VENV/bin/python" ]] || need=$((need + NEED_VENV_GB))
free="$(free_gb)"
(( need == 0 || free >= FLOOR_GB + need )) ||
  stop "$free GB free; this needs $need GB and keeps $FLOOR_GB GB free, so free up $((FLOOR_GB + need - free)) GB first"
echo "Apple silicon, macOS $(sw_vers -productVersion), $("$PY" --version), $free GB free"

# 2. The Python environment, in this folder: mlx-lm with its training extras, every package pinned, wheels only
check="import sys; from importlib.metadata import version as v; sys.exit(v('mlx-lm') != '$MLX_LM_VERSION' or v('mlx') != '$MLX_VERSION' or v('datasets') == '')"
if [[ -x "$VENV/bin/python" ]] && "$VENV/bin/python" -c "$check" 2>/dev/null; then
  echo "venv already has mlx-lm $MLX_LM_VERSION and mlx $MLX_VERSION"
else
  t0="$(now)"
  [[ -x "$VENV/bin/python" ]] || limit 120 "$PY" -m venv "$VENV" || stop "$PY -m venv failed"
  echo "installing mlx-lm $MLX_LM_VERSION and mlx $MLX_VERSION into ./.venv ..."
  limit 1200 "$VENV/bin/python" -m pip install --quiet --only-binary=:all: -r "$HERE/requirements.txt" 2>&1 | mask ||
    stop "pip install -r requirements.txt failed"
  "$VENV/bin/python" -c "$check" || stop "the venv doesn't have mlx-lm $MLX_LM_VERSION and mlx $MLX_VERSION"
  echo "venv: $("$VENV/bin/python" --version), $("$VENV/bin/python" -m pip list 2>/dev/null | tail -n +3 | wc -l | tr -d ' ') packages ($(since "$t0") s)"
fi
[[ -x "$VENV/bin/mlx_lm.generate" && -x "$VENV/bin/mlx_lm.lora" ]] || stop "mlx_lm.generate / mlx_lm.lora are missing from ./.venv/bin"

# 3. The model. Downloaded at its current commit ("main"), which must be the commit the baseline was measured on.
#    The download runs in the background; this prints a line every 15 s for the first minute, then one a minute
#    (it checks every 15 s). No progress for 3 minutes, or over 30
#    minutes in all, stops it; it is tried once more (huggingface_hub resumes a partial download), then it stops.
download() {
  local pid i=0 same=0 last=-1 got
  # plain HTTPS download, no Xet: Xet would also keep a second copy of the model in ~/.cache/huggingface/xet
  HF_HUB_DISABLE_XET=1 HF_HUB_DISABLE_PROGRESS_BARS=1 "$VENV/bin/python" - "$MODEL" > "$STATE_DIR/download.log" 2>&1 <<'EOF' &
import sys
from huggingface_hub import snapshot_download
print(snapshot_download(sys.argv[1], revision="main"))
EOF
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    sleep 1; i=$((i + 1))
    (( i % 15 == 0 )) || continue
    got=$(( $(model_bytes) + $(partial_bytes) ))
    # a line every 15 s for the first minute, then one a minute: a slow connection doesn't fill the screen
    (( i <= 60 || i % 60 == 0 )) && echo "  downloading: $(gb "$got") GB of $(gb "$MODEL_BYTES") GB ($i s)"
    if [[ "$got" == "$last" ]]; then same=$((same + 1)); else same=0; fi; last="$got"
    if (( same >= 12 )); then echo "  no progress for 3 minutes"; kill "$pid" 2>/dev/null; break; fi
    if (( i >= 1800 )); then echo "  still downloading after 30 minutes"; kill "$pid" 2>/dev/null; break; fi
  done
  wait "$pid" 2>/dev/null || return 1
}
if model_ready && [[ "$(cat "$MODEL_DIR/refs/main" 2>/dev/null)" == "$MODEL_REVISION" ]]; then
  echo "model already downloaded: $MODEL ($(gb "$(model_bytes)") GB)"
else
  [[ -n "${HF_TOKEN:-}" ]] && echo "note: HF_TOKEN is set; this model needs no account, the token isn't needed"
  t0="$(now)"
  echo "downloading $MODEL ($(gb "$MODEL_BYTES") GB, Apache 2.0, no account needed) ..."
  if ! download; then
    echo "the download stopped ($(tail -n 1 "$STATE_DIR/download.log" | mask | cut -c1-160)); trying once more"
    sleep 5
    download || stop "the download of $MODEL failed twice: $(tail -n 1 "$STATE_DIR/download.log" | mask | cut -c1-200)"
  fi
  echo "model download: $(since "$t0") s"
fi
got_rev="$(cat "$MODEL_DIR/refs/main" 2>/dev/null)"
[[ "$got_rev" == "$MODEL_REVISION" ]] ||
  stop "the model's main commit is now ${got_rev:0:7}, not ${MODEL_REVISION:0:7}: the baseline was measured on ${MODEL_REVISION:0:7}"
model_ready || stop "the model's files aren't all there"
(( $(model_bytes) == MODEL_BYTES )) || echo "note: the model folder has $(model_bytes) bytes, the Hub lists $MODEL_BYTES"

# 4. The test notes are the playlist's, unchanged
( cd "$HERE" && shasum -a 256 -c notes/SHA256SUMS > /dev/null ) || stop "notes/ doesn't match notes/SHA256SUMS: the test notes were changed"

echo "installed: mlx-lm $MLX_LM_VERSION, mlx $MLX_VERSION, $MODEL (${MODEL_REVISION:0:7}, $(gb "$(model_bytes)") GB), 20 test notes ($(since "$T_START") s)"
echo "next: source .venv/bin/activate, then python baseline.py"
