#!/bin/bash
# Check the baseline setup. Every check is real: the Mac, this folder's Python environment and its pinned packages,
# the mlx_lm commands, the model at the pinned commit, the test notes against their hashes, and one real task: the
# check note (never scored) through plain Qwen3-1.7B with the same settings as baseline.py, its reply parsed and
# scored. Then what must NOT be there: mlx-lm's default model, a Python left running, a login item.
# Prints ALL CHECKS PASSED, or the first check that failed. Prints no home path, account or host name.
#   ./verify.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/common.sh"
n=0
ok()   { n=$((n + 1)); printf '%2d ok   %s\n' "$n" "$1"; }
fail() { n=$((n + 1)); printf '%2d FAIL %s\n' "$n" "$1"; exit 1; }
cd "$HERE" || fail "can't enter this folder"

[[ "$(uname -m)" == arm64 ]] && ok "Apple silicon (arm64), macOS $(sw_vers -productVersion)" || fail "not arm64"
pyv="$("$VENV/bin/python" -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])' 2>/dev/null)"
[[ -n "$pyv" ]] && "$VENV/bin/python" -c 'import sys; sys.exit(sys.version_info < (3, 11))' &&
  ok "venv Python $pyv (3.11 or newer)" || fail "no ./.venv with Python 3.11+ (./install.sh)"
vers="$("$VENV/bin/python" -c 'from importlib.metadata import version as v; print(v("mlx-lm"), v("mlx"))' 2>/dev/null)"
[[ "$vers" == "$MLX_LM_VERSION $MLX_VERSION" ]] && ok "mlx-lm $MLX_LM_VERSION and mlx $MLX_VERSION in the venv" ||
  fail "the venv has mlx-lm/mlx '$vers', not $MLX_LM_VERSION $MLX_VERSION (./install.sh)"
drift="$("$VENV/bin/python" -m pip freeze 2>/dev/null | grep -v -x -F -f <(grep -v '^#' requirements.txt | sed 's/\[[a-z]*\]//') | grep -v '^$' || true)"
[[ -z "$drift" ]] && ok "every package in the venv is the version pinned in requirements.txt" ||
  fail "packages not as pinned: $(echo "$drift" | head -n 3 | tr '\n' ' ')"
imp="$(limit 120 "$VENV/bin/python" -c 'import mlx.core as mx, mlx_lm; print(mx.default_device())' 2>&1 | tail -n 1)"
[[ "$imp" == *gpu* ]] && ok "mlx_lm imports; MLX runs on the GPU ($imp)" || fail "import mlx_lm: '$(echo "$imp" | mask | cut -c1-120)'"
[[ -x "$VENV/bin/mlx_lm.generate" && -x "$VENV/bin/mlx_lm.lora" ]] && ok "the mlx_lm.generate and mlx_lm.lora commands are there" ||
  fail "mlx_lm.generate or mlx_lm.lora is missing from ./.venv/bin"

rev="$(cat "$MODEL_DIR/refs/main" 2>/dev/null)"
model_ready && [[ "$rev" == "$MODEL_REVISION" ]] &&
  ok "$MODEL on disk at commit ${MODEL_REVISION:0:7} ($(gb "$(model_bytes)") GB)" ||
  fail "$MODEL isn't downloaded at commit ${MODEL_REVISION:0:7} (found '${rev:0:7}'; ./install.sh)"
shasum -a 256 -c notes/SHA256SUMS > /dev/null 2>&1 &&
  ok "the 20 test notes, their answers and prompt.txt match notes/SHA256SUMS" || fail "the test set doesn't match notes/SHA256SUMS"
nn="$(ls notes/note-*.txt 2>/dev/null | wc -l | tr -d ' ')"
na="$("$VENV/bin/python" -c 'import json; print(len([k for k in json.load(open("notes/answers.json")) if k.startswith("note-")]))' 2>/dev/null)"
[[ "$nn" == 20 && "$na" == 20 ]] && ok "20 notes, 20 answers" || fail "$nn notes and ${na:-no} answers (20 each expected)"

# The real task: the check note through the model, scored by the same script
t0="$(now)"
out="$(limit 600 "$VENV/bin/python" baseline.py --only check 2>&1)"; rc=$?
took="$(since "$t0")"
res="$(echo "$out" | grep '^check: ' | tail -n 1)"
[[ $rc == 0 && "$res" == *"fields right"* ]] && ok "baseline.py on the check note: ${res#check: } ($took s in all)" ||
  fail "baseline.py --only check: '$(echo "$out" | tail -n 2 | tr '\n' ' ' | mask | cut -c1-200)'"
rm -f runs/baseline-*-check.jsonl; rmdir runs 2>/dev/null

[[ -f "$STATE" ]] && source "$STATE"
if [[ "${DEFAULT_MODEL_EXISTED:-no}" == no && -e "$HF_HUB/$DEFAULT_MODEL_DIR" ]]; then
  fail "mlx-lm's default model (Llama-3.2-3B-Instruct-4bit) was downloaded: a command ran without --model"
fi
ok "mlx-lm's default model wasn't downloaded (every command names --model)"
ours_running && fail "a Python from this folder is still running" || ok "no Python from this folder left running"
agents="$(ls "$HOME/Library/LaunchAgents" 2>/dev/null | grep -i -E 'mlx|huggingface|qwen' || true)"
[[ -z "$agents" ]] && ok "no login item or LaunchAgent" || fail "a LaunchAgent was added: $agents"

echo "ALL CHECKS PASSED"
