#!/bin/bash
# Check the LM Studio (llmster + lms) install with the model in GGUF and/or MLX. Every check is real: the files, a new
# shell's PATH, the running engine, both runtimes, the models on disk, each one loaded at context 4096 and giving a
# real answer, and what must NOT be there (an open network port, a login, a login item).
# Works with both models or with only the one you kept. Prints ALL CHECKS PASSED, or the first check that failed.
# Prints no home path, account or host name.
#   ./verify.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/state.sh"
n=0
ok()   { n=$((n + 1)); printf '%2d ok   %s\n' "$n" "$1"; }
fail() { n=$((n + 1)); printf '%2d FAIL %s\n' "$n" "$1"; exit 1; }
ps_field() {   # $1 `lms ps --json`, $2 identifier, $3 field
  local i=0 v
  while v="$(printf '%s' "$1" | plutil -extract "$i.identifier" raw -o - - 2>/dev/null)"; do
    [[ "$v" == "$2" ]] && { printf '%s' "$1" | plutil -extract "$i.$3" raw -o - - 2>/dev/null; return 0; }
    i=$((i + 1))
  done
}

[[ "$(uname -m)" == arm64 ]] && ok "Apple silicon (arm64), macOS $(sw_vers -productVersion)" || fail "not arm64"
[[ -x "$LMS_HOME/llmster/$LLMSTER_VERSION/llmster" ]] && ok "llmster $LLMSTER_VERSION installed" || fail "llmster $LLMSTER_VERSION missing"
v="$(limit 30 "$LMS" --version 2>/dev/null | tr -d '\n')"
[[ "$v" == *"CLI commit"* ]] && ok "lms CLI ($v)" || fail "lms doesn't run"
(( $(path_block_count "$HOME/.zshrc") == 1 )) && ok "one PATH block in ~/.zshrc" || fail "~/.zshrc has $(path_block_count "$HOME/.zshrc") LM Studio PATH blocks, not 1"
found="$(env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin TERM=xterm-256color zsh -i -c 'command -v lms' 2>/dev/null | tail -n 1)"
[[ "$found" == "$LMS" ]] && ok "a new terminal finds lms" || fail "a new zsh doesn't find lms on its PATH"

daemon_running && ok "the llmster engine is running" || fail "the engine isn't running (lms daemon up)"
rt="$(runtimes)"
gg="$(echo "$rt" | grep -o 'llama.cpp[^ ]*@[0-9.]*' | head -n 1)"; ml="$(echo "$rt" | grep -o 'mlx-llm[^ ]*@[0-9.]*' | head -n 1)"
[[ -n "$gg" && "$rt" == *GGUF* ]] && ok "GGUF runtime: ${gg%%-mac*}@${gg##*@}" || fail "no llama.cpp (GGUF) runtime in lms runtime ls"
[[ -n "$ml" && "$rt" == *MLX* ]] && ok "MLX runtime: ${ml%%-mac*}@${ml##*@}" || fail "no MLX runtime in lms runtime ls"

have=()
has_gguf && have+=(gguf); has_mlx && have+=(mlx)
(( ${#have[@]} )) && ok "on disk: $(for f in "${have[@]}"; do [[ $f == gguf ]] && echo "$GGUF_KEY (GGUF)" || echo "$MLX_KEY (MLX)"; done | paste -s -d, - | sed 's/,/, /g')" ||
  fail "neither $GGUF_KEY (GGUF) nor $MLX_KEY (MLX) is downloaded (./install.sh)"
[[ -z "$(find "$LMS_HOME/models" -name 'downloading_*.part' 2>/dev/null)" ]] && ok "no half-finished download" || fail "a half-finished download (.part) is in the models folder"

for f in "${have[@]}"; do
  if [[ $f == gguf ]]; then key="$GGUF_KEY"; label=GGUF; else key="$MLX_KEY"; label=MLX; fi
  id="riy-verify-$f"
  limit 60 "$LMS" unload "$id" > /dev/null 2>&1 < /dev/null
  t0="$(now)"
  out="$(limit 300 "$LMS" load "$key" -c "$CTX" --parallel 1 --identifier "$id" -y 2>&1 < /dev/null)" ||
    fail "$label: lms load $key failed: $(echo "$out" | tr '\r' '\n' | grep -v -E 'Loading .*%' | grep . | tail -n 3 | tr '\n' ' ' | mask | cut -c1-300)"
  ps="$(limit 30 "$LMS" ps --json 2>/dev/null < /dev/null)"
  ctx="$(ps_field "$ps" "$id" contextLength)"; eng="$(ps_field "$ps" "$id" engine)"
  [[ "$ctx" == "$CTX" ]] && ok "$label loads at context $CTX on $eng ($(since "$t0") s)" ||
    { limit 60 "$LMS" unload "$id" > /dev/null 2>&1 < /dev/null; fail "$label loaded with context '${ctx}', not $CTX"; }
  t0="$(now)"
  answer="$(limit 300 "$LMS" chat "$id" --dont-fetch-catalog -p "What is 17 plus 25? Reply with the number only." < /dev/null 2>/dev/null)"
  took="$(since "$t0")"
  limit 60 "$LMS" unload "$id" > /dev/null 2>&1 < /dev/null
  [[ "$answer" == *42* ]] && ok "$label gives a real answer: 17 + 25 = 42 ($took s)" ||
    fail "$label: the answer to 17 + 25 wasn't 42: '$(echo "$answer" | tr '\n' ' ' | cut -c1-80)'"
done

# Nothing listens for other machines: every port the engine opened is bound to localhost
pids="$(pgrep -x llmster; pgrep -f "$LMS_HOME/")"
open="$(for p in $pids; do lsof -nP -a -p "$p" -iTCP -sTCP:LISTEN 2>/dev/null | awk 'NR>1 {print $9}'; done | sort -u)"
wide="$(echo "$open" | grep -v -E '^(127\.0\.0\.1|\[::1\]|localhost):' | grep -v '^$' || true)"
[[ -z "$wide" ]] && ok "no port open to other machines ($(echo "$open" | grep -c . | tr -d ' ') on localhost only)" || fail "the engine listens beyond this Mac: $wide"

who="$(limit 30 "$LMS" whoami 2>&1 < /dev/null)"
[[ "$who" == *[Nn]ot* ]] && ok "no LM Studio account logged in" || fail "lms whoami shows a login"
agents="$(ls "$HOME/Library/LaunchAgents" 2>/dev/null | grep -i -E 'lmstudio|llmster|elementlabs' || true)"
[[ -z "$agents" ]] && ok "no login item or LaunchAgent" || fail "a LaunchAgent was added: $agents"

echo "ALL CHECKS PASSED"
