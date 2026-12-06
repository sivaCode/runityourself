#!/bin/bash
# LoRA on your Mac, part 1 (what a LoRA is): nothing to install. This script reads today's copies of the public
# pages the video quotes (Hugging Face model API and pages, arXiv, GitHub, agent-skills docs) into .check/, so that
# verify.sh and sizes.sh can check every number and licence shown on screen. No model is downloaded, no account is
# used, nothing outside this folder is changed. Idempotent: every run starts from an empty .check/.
# Needs: bash, curl, jq, perl (all in macOS). Tested versions are listed in README.md.
set -euo pipefail
DIR="$(cd "$(dirname "$0")" && pwd)"
C="$DIR/.check"
UA="runityourself-check/1.0"
for t in curl jq perl; do command -v "$t" >/dev/null || { echo "FAIL: $t not found"; exit 1; }; done

rm -rf "$C"
mkdir -p "$C"
start=$(date +%s)
n=0

# fetch NAME URL: one page, time-boxed (120 s), retried once, then a clear failure.
fetch() {
  local out="$C/$1" url="$2" try
  for try in 1 2; do
    if perl -e 'alarm 120; exec @ARGV' -- curl -fsSL -g --max-time 110 -A "$UA" -o "$out" "$url"; then
      n=$((n + 1))
      echo "  read $1"
      return 0
    fi
    echo "  retrying $1"
    sleep 3
  done
  echo "FAIL: could not read $url"
  exit 1
}

echo "Reading the public pages this video quotes:"
# The three adapters and their base models, plus the course's model (Qwen3-1.7B). ?blobs=true lists file sizes.
for id in gagan1985/qwen3-0.6b-indian-address-parser thomaseibner/whisper-large-v3-turbo-us-atc-v3 \
  artificialguybr/ICONS-REDMOND-ZIMAGETURBO Qwen/Qwen3-0.6B openai/whisper-large-v3-turbo Tongyi-MAI/Z-Image-Turbo \
  Qwen/Qwen3-1.7B; do
  fetch "hf-${id//\//__}.json" "https://huggingface.co/api/models/$id?blobs=true"
done
# The base pages: their model tree shows how many adapters people have published for each base.
for id in Qwen/Qwen3-0.6B openai/whisper-large-v3-turbo Tongyi-MAI/Z-Image-Turbo Qwen/Qwen3-1.7B; do
  fetch "page-${id//\//__}.html" "https://huggingface.co/$id"
done
# Licence files where the repo has one.
fetch "LICENSE-thomaseibner-atc-v3.txt" "https://huggingface.co/thomaseibner/whisper-large-v3-turbo-us-atc-v3/raw/main/LICENSE"
fetch "LICENSE-qwen3-0.6b.txt" "https://huggingface.co/Qwen/Qwen3-0.6B/raw/main/LICENSE"
# The LoRA paper (Hu et al., arXiv 2106.09685): title, versions, abstract.
fetch "arxiv-2106.09685.xml" "https://export.arxiv.org/api/query?id_list=2106.09685"
# The course's tool, mlx-lm, and the paper's reference code.
fetch "gh-mlx-lm.json" "https://api.github.com/repos/ml-explore/mlx-lm"
fetch "gh-mlx-lm-release.json" "https://api.github.com/repos/ml-explore/mlx-lm/releases/latest"
fetch "LICENSE-mlx-lm.txt" "https://raw.githubusercontent.com/ml-explore/mlx-lm/main/LICENSE"
fetch "gh-microsoft-LoRA.json" "https://api.github.com/repos/microsoft/LoRA"
# Agent skills, for "how a skill differs from a LoRA": Anthropic's docs page and the open spec (markdown versions).
fetch "skills-anthropic-overview.md" "https://platform.claude.com/docs/en/agents-and-tools/agent-skills/overview.md"
fetch "skills-agentskills-home.md" "https://agentskills.io/home.md"
fetch "skills-agentskills-spec.md" "https://agentskills.io/specification.md"

date -u '+%Y-%m-%d %H:%M UTC' > "$C/read-at.txt"
echo "ready: $n public pages read in $(( $(date +%s) - start )) s (nothing installed)"
