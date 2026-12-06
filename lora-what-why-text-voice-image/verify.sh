#!/bin/bash
# LoRA on your Mac, part 1: verify. Nothing is installed in this part, so verify checks every public fact the video
# quotes against today's copies (install.sh) and the episode's dated captures: each adapter and base model's licence,
# gated flag and file size, the adapter counts on the base pages, the paper's abstract numbers, mlx-lm's licence and
# release, what the agent-skills pages say a skill is, and that every source file is present and unchanged.
# Prints ALL CHECKS PASSED or the failing checks. The numbers expected below were read on research day, 5 Dec 2026;
# the agent-skills lines on 6 Dec 2026 (../RESEARCH.md §Agent skill vs LoRA, ../sources.csv S21-S22).
set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
C="$DIR/.check"
E="${RIY_EPISODE_DIR:-$DIR/..}"   # the episode folder (sources.csv, captures/)
pass=0
nfail=0
ok()   { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad()  { nfail=$((nfail + 1)); printf '  FAIL  %s\n' "$1"; }
note() { printf '  note  %s\n' "$1"; }

[ -s "$C/read-at.txt" ] || { echo "FAIL: no copies of today's pages: run ./install.sh first"; exit 1; }
echo "Checking the facts this video quotes (pages read $(cat "$C/read-at.txt")):"

# --- Hugging Face: licence, not gated (no sign-in), base model, file size, commit since research
sz() { jq --arg re "$2" '[.siblings[] | select(.rfilename | test($re)) | .size] | add // 0' "$C/hf-$1.json"; }
# hf ID LICENCE BASE("-" for a base model) FILE_RE BYTES RESEARCH_SHA
hf() {
  local f="${1//\//__}" lic gated base bytes sha e=0
  lic=$(jq -r '.cardData.license // "none"' "$C/hf-$f.json")
  gated=$(jq -r '.gated' "$C/hf-$f.json")
  base=$(jq -r '.cardData.base_model // "-" | if type == "array" then .[0] else . end' "$C/hf-$f.json")
  bytes=$(sz "$f" "$4")
  sha=$(jq -r '.sha' "$C/hf-$f.json")
  [ "$lic" = "$2" ]     || { bad "$1: licence is '$lic', expected '$2'"; e=1; }
  [ "$gated" = "false" ] || { bad "$1: gated is '$gated' (a sign-in would be needed)"; e=1; }
  [ "$3" = "-" ] || [ "$base" = "$3" ] || { bad "$1: base model is '$base', expected '$3'"; e=1; }
  [ "$bytes" = "$5" ]   || { bad "$1: weights are $bytes bytes, expected $5"; e=1; }
  [ "$e" = 1 ] || ok "$1: $2, not gated, $(printf "%'d" "$bytes") bytes"
  [ "$sha" = "$6" ] || note "$1 has a new commit since 5 Dec (${sha:0:7}); licence and size re-checked above"
}
echo "Adapters and base models (Hugging Face API):"
hf gagan1985/qwen3-0.6b-indian-address-parser apache-2.0 Qwen/Qwen3-0.6B '^mlx/adapters\.safetensors$' 23093000 ab2d9f65110aeedbcf090afcf3600ecb3c2c2354
hf Qwen/Qwen3-0.6B apache-2.0 - '^model\.safetensors$' 1503300328 c1899de289a04d12100db370d81485cdf75e47ca
hf thomaseibner/whisper-large-v3-turbo-us-atc-v3 mit openai/whisper-large-v3-turbo '^adapter_model\.safetensors$' 55769968 d1ec48290647ea6daf0602c48ef77c7d288d5983
hf openai/whisper-large-v3-turbo mit - '^model\.safetensors$' 1617824864 41f01f3fe87f28c78e2fbf8b568835947dd65ed9
hf artificialguybr/ICONS-REDMOND-ZIMAGETURBO apache-2.0 Tongyi-MAI/Z-Image-Turbo 'Icons_Redmond\.safetensors$' 85094872 e5d780879dd11648391e12e0702cf93dfd8de5d5
hf Tongyi-MAI/Z-Image-Turbo apache-2.0 - '^transformer/.*\.safetensors$' 24619690888 f332072aa78be7aecdf3ee76d5c247082da564a6
hf Qwen/Qwen3-1.7B apache-2.0 - '^model-0000[12]-of-00002\.safetensors$' 4063515592 70d244cc86ccca08cf5af4e1e306ecf908b1ad5e

grep -q "MIT License" "$C/LICENSE-thomaseibner-atc-v3.txt" && ok "voice adapter LICENSE file: MIT License" \
  || bad "voice adapter LICENSE file doesn't say MIT License"
grep -q "Apache License" "$C/LICENSE-qwen3-0.6b.txt" && ok "Qwen3-0.6B LICENSE file: Apache License" \
  || bad "Qwen3-0.6B LICENSE file doesn't say Apache License"

# --- One base, many adapters: the count in each base page's model tree (it only grows; 5 Dec counts are the floor)
# adapters PAGE NAME MIN
adapters() {
  local n
  n=$(perl -0777 -ne 'if (/>Adapters<.{0,800}?([\d,]+)\s*models?/s) { ($x = $1) =~ s/,//g; print $x }' "$C/page-$1.html")
  if [ -z "$n" ]; then bad "$2: no adapter count found on its page"
  elif [ "$n" -ge "$3" ]; then ok "$2: $(printf "%'d" "$n") adapters on its page (5 Dec: $(printf "%'d" "$3"))"
  else bad "$2: $n adapters on its page, fewer than the $3 read on 5 Dec"; fi
}
echo "Adapters published for each base (model tree on the base page):"
adapters Qwen__Qwen3-0.6B Qwen3-0.6B 808
adapters Qwen__Qwen3-1.7B Qwen3-1.7B 1136
adapters openai__whisper-large-v3-turbo whisper-large-v3-turbo 180
adapters Tongyi-MAI__Z-Image-Turbo Z-Image-Turbo 895

# --- The paper: arXiv 2106.09685
echo "The LoRA paper (arXiv API):"
ax=$(tr -s ' \n\t' '   ' < "$C/arxiv-2106.09685.xml")
ver=$(printf '%s' "$ax" | grep -o '2106\.09685v[0-9]*' | head -1)
case "$ax" in *"LoRA: Low-Rank Adaptation of Large Language Models"*) ok "title: LoRA: Low-Rank Adaptation of Large Language Models (${ver:-no version})";;
  *) bad "arXiv 2106.09685: title not found";; esac
[ "$ver" = "2106.09685v2" ] || note "arXiv lists $ver (v2 on 5 Dec): re-read the abstract"
for q in "freezes the pre-trained model weights" "reduce the number of trainable parameters by 10,000 times" \
         "the GPU memory requirement by 3 times"; do
  case "$ax" in *"$q"*) ok "abstract: \"$q\"";; *) bad "abstract no longer says \"$q\"";; esac
done

# --- The course's tool and the paper's code (GitHub)
echo "mlx-lm and microsoft/LoRA (GitHub API):"
[ "$(jq -r '.license.spdx_id' "$C/gh-mlx-lm.json")" = "MIT" ] && [ "$(jq -r '.archived' "$C/gh-mlx-lm.json")" = "false" ] \
  && ok "ml-explore/mlx-lm: MIT, not archived" || bad "ml-explore/mlx-lm: licence not MIT or archived"
grep -q "MIT License" "$C/LICENSE-mlx-lm.txt" && grep -q "Apple Inc" "$C/LICENSE-mlx-lm.txt" \
  && ok "mlx-lm LICENSE file: MIT License, Apple Inc." || bad "mlx-lm LICENSE file changed"
tag=$(jq -r '.tag_name' "$C/gh-mlx-lm-release.json")
pub=$(jq -r '.published_at' "$C/gh-mlx-lm-release.json")
age=$(( ( $(date -u +%s) - $(date -j -u -f '%Y-%m-%dT%H:%M:%SZ' "$pub" +%s) ) / 86400 ))
[ "$age" -le 365 ] && ok "mlx-lm latest release $tag, ${pub:0:10} ($age days old, inside 12 months)" \
  || bad "mlx-lm latest release $tag is $age days old (over 12 months)"
[ "$tag" = "v0.32.2" ] || note "mlx-lm has a newer release than research's v0.32.2: $tag"
[ "$(jq -r '.license.spdx_id' "$C/gh-microsoft-LoRA.json")" = "MIT" ] && ok "microsoft/LoRA (the paper's code): MIT" \
  || bad "microsoft/LoRA licence is not MIT"

# --- Agent skills (how a skill differs from a LoRA): the lines the video takes from the two pages (S21, S22)
# says FILE NAME QUOTE...: every quote on today's copy (markdown marks and curly quotes ignored)
says() {
  local f="$C/$1" name="$2" txt q miss=""; shift 2
  [ -s "$f" ] || { bad "$name: page not read"; return; }
  txt=$(perl -0777 -pe 's/\x{2019}|\xe2\x80\x99/\x27/g; s/[`\\*]//g; s/\s+/ /g' "$f")
  for q in "$@"; do case "$txt" in *"$q"*) ;; *) miss="$miss \"$q\"";; esac; done
  [ -z "$miss" ] && ok "$name: $# lines as quoted" || bad "$name no longer says:$miss"
}
echo "Agent skills: instructions read into context (Anthropic docs, agentskills.io):"
says skills-anthropic-overview.md "Anthropic docs, Agent Skills" "Every Skill requires a SKILL.md file" \
  "Only then does this content enter the context window" "~100 tokens per Skill" "Under 5k tokens"
says skills-agentskills-home.md "agentskills.io overview" "a skill is a folder containing a SKILL.md file" \
  "the agent reads the full SKILL.md instructions into context" "version-controlled folders that agents load on demand"
says skills-agentskills-spec.md "agentskills.io specification" "There are no format restrictions" "< 5000 tokens"

# --- One real task: the size comparison the video shows (sizes.sh)
echo "The size comparison (sizes.sh):"
out=$(bash "$DIR/sizes.sh" 2>&1)
rc=$?
rows=$(printf '%s\n' "$out" | grep -c 'the adapter is')
pcts=$(printf '%s\n' "$out" | grep -o 'is [0-9.]*%' | tr -d 'is%' | tr -s ' \n' ' ' | sed 's/^ //; s/ $//')
[ "$rc" = 0 ] && [ "$rows" = 3 ] && [ "$pcts" = "1.54 3.45 0.35" ] \
  && ok "sizes.sh: 3 adapters, 1.54% / 3.45% / 0.35% of their bases" || bad "sizes.sh: exit $rc, $rows rows, percentages '$pcts'"

# --- The episode's dated captures: every source row has a url and a date, every file is present and unchanged
echo "The episode's sources and captures:"
if [ -f "$E/sources.csv" ]; then
  res=$(cd "$E" && perl -ne '
    next if $. == 1; chomp; s/\r$//; next unless length;
    @f = (); while (/\G(?:"((?:[^"]|"")*)"|([^,]*))(,|$)/g) { push @f, defined $1 ? $1 =~ s/""/"/gr : $2; last if $3 eq "" }
    $rows++;
    $nodate++ unless $f[5] =~ /^\d{4}-\d{2}-\d{2}$/ && $f[3] =~ /^\S+$/;
    for $p (split /;\s*/, $f[6]) { $paths++; @g = glob($p); unless (@g && -e $g[0]) { $miss++; print STDERR "missing: $p\n" } }
    END { printf "%d %d %d %d\n", $rows, $paths, $miss // 0, $nodate // 0 }' sources.csv)
  read -r rows paths miss nodate <<< "$res"
  [ "$miss" = 0 ] && [ "$nodate" = 0 ] && [ "$rows" -ge 6 ] \
    && ok "sources.csv: $rows sources, each with a url and a capture date; all $paths file paths present" \
    || bad "sources.csv: $rows sources, $miss of $paths file paths missing, $nodate rows without a url or date"
  for m in "$E"/captures/MANIFEST-*.sha256; do
    [ -f "$m" ] || { bad "no captures/MANIFEST-*.sha256"; break; }
    total=$(grep -c . "$m")
    badh=$(cd "$E" && shasum -a 256 -c -q "captures/${m##*/}" 2>&1 | grep -c .)
    [ "$badh" = 0 ] && ok "${m##*/}: all $total capture hashes match" || bad "${m##*/}: $badh of $total captures changed or missing"
  done
else
  bad "episode folder not found (set RIY_EPISODE_DIR to the folder that holds sources.csv)"
fi

echo
if [ "$nfail" -gt 0 ]; then
  echo "$nfail CHECK(S) FAILED ($pass passed)"
  exit 1
fi
echo "$pass checks passed"
echo "ALL CHECKS PASSED"
