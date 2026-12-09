#!/bin/bash
# Remove everything install.sh (or the steps in the video) added: this folder's Python environment (.venv), the
# baseline logs (./runs) and the Qwen3-1.7B model from your Hugging Face cache (3.45 GB). The notes, the prompt and
# the scripts stay: they are this folder's files. Nothing else in your Hugging Face cache is touched.
# The Mac is put back as install.sh found it (.state/before.env): a model that was already in your cache before
# install.sh ran is left there. Without a saved state (you made the venv yourself), the model is removed too, unless
# you run it as KEEP_MODEL=1 ./uninstall.sh.
# Works from any state: installed or not, half downloaded or not, a generation still running or not.
#   ./uninstall.sh
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/common.sh"
problems=0
note() { echo "note: $*"; }
bad()  { echo "PROBLEM: $*"; problems=$((problems + 1)); }

MODEL_EXISTED=no LOCK_EXISTED=no DEFAULT_MODEL_EXISTED=yes HF_HUB_EXISTED=yes HF_LOCKS_EXISTED=yes HF_HOME_EXISTED=yes
DOT_CACHE_EXISTED=yes VENV_EXISTED=no RUNS_EXISTED=no PY_HISTORY_EXISTED=yes XET_EXISTED=yes
if [[ -f "$STATE" ]]; then source "$STATE"
else note "no saved state: removing ./.venv, ./runs and the $MODEL model$([[ -n "${KEEP_MODEL:-}" ]] && echo " (kept: KEEP_MODEL is set)")"; fi
[[ -n "${KEEP_MODEL:-}" ]] && MODEL_EXISTED=yes LOCK_EXISTED=yes

# 1. A generation or a download still running from this folder's venv
pids="$(ours_pids)"
if [[ -n "$pids" ]]; then
  kill $pids 2>/dev/null; sleep 2
  pids="$(ours_pids)"; [[ -n "$pids" ]] && { kill -9 $pids 2>/dev/null; sleep 1; }
  note "stopped a Python that was still running from this folder"
fi
ours_running && bad "a Python from this folder is still running"

# 2. The files
if [[ "$VENV_EXISTED" == yes ]]; then note "./.venv was there before install.sh ran: left alone"; else rm -rf "$VENV" || bad "could not delete ./.venv"; fi
if [[ "$RUNS_EXISTED" == yes ]]; then note "./runs was there before install.sh ran: left alone"; else rm -rf "$HERE/runs" || bad "could not delete ./runs"; fi
rm -rf "$HERE/__pycache__"
if [[ "$MODEL_EXISTED" == yes ]]; then
  [[ -e "$MODEL_DIR" ]] && note "the $MODEL model was in your Hugging Face cache before: left alone"
else
  rm -rf "$MODEL_DIR" || bad "could not delete the model folder"
fi
[[ "$LOCK_EXISTED" == yes ]] || rm -rf "$LOCK_DIR"
# without --model, mlx_lm.generate downloads its default model; remove it only if it came after install.sh
[[ "$DEFAULT_MODEL_EXISTED" == yes ]] || rm -rf "$HF_HUB/$DEFAULT_MODEL_DIR" "$HF_HUB/.locks/$DEFAULT_MODEL_DIR"
# the empty folders the download made, if they weren't there before
[[ "$HF_LOCKS_EXISTED" == yes ]] || rmdir "$HF_HUB/.locks" 2>/dev/null || true
[[ "$XET_EXISTED" == yes ]] || rm -rf "${HF_HOME:-$HOME/.cache/huggingface}/xet"
[[ "$HF_HUB_EXISTED" == yes ]] || rmdir "$HF_HUB" 2>/dev/null || true
[[ "$HF_HOME_EXISTED" == yes ]] || rmdir "${HF_HOME:-$HOME/.cache/huggingface}" 2>/dev/null || true
[[ "$DOT_CACHE_EXISTED" == yes ]] || rmdir "$HOME/.cache" 2>/dev/null || true
[[ "$PY_HISTORY_EXISTED" == yes ]] || rm -f "$HOME/.python_history"

# 3. Nothing left behind
[[ "$VENV_EXISTED" != yes && -e "$VENV" ]] && bad "./.venv is still there"
[[ "$RUNS_EXISTED" != yes && -e "$HERE/runs" ]] && bad "./runs is still there"
[[ "$MODEL_EXISTED" != yes && -e "$MODEL_DIR" ]] && bad "the model folder is still there"
agents="$(ls "$HOME/Library/LaunchAgents" 2>/dev/null | grep -i -E 'mlx|huggingface|qwen' || true)"
[[ -n "$agents" ]] && bad "a LaunchAgent is still there: $agents"

if (( problems )); then echo "uninstall finished with $problems problem(s)"; exit 1; fi
rm -rf "$STATE_DIR"
echo "removed: ./.venv, ./runs$([[ "$MODEL_EXISTED" == yes ]] || echo ", the $MODEL model"); the Mac is as install.sh found it"
