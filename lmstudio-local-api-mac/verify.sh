#!/bin/bash
# Check LM Studio's local, OpenAI-compatible server (llmster + lms) and the Python client. Every check is real: the
# files, a new shell's PATH, the running engine and server, the port bound to this Mac only, the model list, one
# answer through curl and one through the official OpenAI Python client (only base_url changed), and what must NOT
# be there (a port open to other machines, a login, a login item).
# Prints ALL CHECKS PASSED, or the first check that failed. Prints no home path, account or host name.
#   ./verify.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"
source "$HERE/lib/state.sh"
n=0
ok()   { n=$((n + 1)); printf '%2d ok   %s\n' "$n" "$1"; }
fail() { n=$((n + 1)); printf '%2d FAIL %s\n' "$n" "$1"; exit 1; }
Q='What is 17 plus 25? Reply with the number only.'

[[ "$(uname -m)" == arm64 ]] && ok "Apple silicon (arm64), macOS $(sw_vers -productVersion)" || fail "not arm64"
[[ -x "$LMS_HOME/llmster/$LLMSTER_VERSION/llmster" ]] && ok "llmster $LLMSTER_VERSION installed" || fail "llmster $LLMSTER_VERSION missing"
v="$(limit 30 "$LMS" --version 2>/dev/null | tr -d '\n')"
[[ "$v" == *"CLI commit"* ]] && ok "lms CLI ($v)" || fail "lms doesn't run"
found="$(env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin TERM=xterm-256color zsh -i -c 'command -v lms' 2>/dev/null | tail -n 1)"
[[ "$found" == "$LMS" ]] && ok "a new terminal finds lms" || fail "a new zsh doesn't find lms on its PATH"
daemon_running && ok "the llmster engine is running" || fail "the engine isn't running (lms daemon up)"
gg="$(runtimes | grep -o 'llama.cpp[^ ]*@[0-9.]*' | head -n 1)"
[[ -n "$gg" ]] && ok "GGUF runtime: ${gg%%-mac*}@${gg##*@}" || fail "no llama.cpp (GGUF) runtime in lms runtime ls"
has_model && ok "on disk: $MODEL_KEY (GGUF)" || fail "$MODEL_KEY isn't downloaded (./install.sh)"

# The server: running, on port 1234, and only this Mac can reach it
st="$(limit 30 "$LMS" server status 2>&1 < /dev/null)"
[[ "$st" == *"running on port $PORT"* ]] && ok "the server is running on port $PORT" || fail "lms server status: '$(echo "$st" | tail -n 1 | mask)' (lms server start)"
on="$(port_listeners)"
wide="$(echo "$on" | grep -v -E '^(127\.0\.0\.1|\[::1\]):' | grep -v '^$' || true)"
[[ -n "$on" && -z "$wide" ]] && ok "port $PORT listens on $(echo "$on" | sed 's/:[0-9]*$//' | paste -s -d, - | sed 's/,/, /g') only (this Mac)" ||
  fail "port $PORT: '$(echo "$on" | tr '\n' ' ')' (it must be 127.0.0.1 only)"
pids="$(pgrep -x llmster; pgrep -f "$LMS_HOME/")"
open="$(for p in $pids; do lsof -nP -a -p "$p" -iTCP -sTCP:LISTEN 2>/dev/null | awk 'NR>1 {print $9}'; done | sort -u)"
wide="$(echo "$open" | grep -v -E '^(127\.0\.0\.1|\[::1\]|localhost):' | grep -v '^$' || true)"
[[ -z "$wide" ]] && ok "no LM Studio port open to other machines ($(echo "$open" | grep -c . | tr -d ' ') on localhost)" || fail "the engine listens beyond this Mac: $wide"

# The OpenAI-compatible API, with curl
t0="$(now)"; models="$(limit 30 curl -fsS "$API/models" 2>&1)"
[[ "$models" == *"\"id\": \"$MODEL_KEY\""* || "$models" == *"\"id\":\"$MODEL_KEY\""* ]] &&
  ok "GET /v1/models lists $MODEL_KEY ($(since "$t0") s)" || fail "GET /v1/models doesn't list $MODEL_KEY: $(echo "$models" | head -c 200 | mask)"
t0="$(now)"
body="{\"model\":\"$MODEL_KEY\",\"messages\":[{\"role\":\"user\",\"content\":\"$Q\"}],\"temperature\":0}"
answer="$(limit 300 curl -fsS "$API/chat/completions" -H "Content-Type: application/json" -d "$body" 2>&1)"
took="$(since "$t0")"
content="$(printf '%s' "$answer" | plutil -extract choices.0.message.content raw -o - - 2>/dev/null)"
[[ "$content" == *42* ]] && ok "POST /v1/chat/completions with curl: 17 + 25 = 42 ($took s)" ||
  fail "curl chat: the answer wasn't 42: '$(echo "${content:-$answer}" | tr '\n' ' ' | cut -c1-120 | mask)'"

# The official OpenAI Python client, pointed at this Mac
pyv="$("$VENV/bin/python" -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])' 2>/dev/null)"
[[ -n "$pyv" ]] && "$VENV/bin/python" -c 'import sys; sys.exit(sys.version_info < (3, 10))' &&
  ok "venv Python $pyv (3.10 or newer)" || fail "no ./.venv with Python 3.10+ (./install.sh)"
ov="$("$VENV/bin/python" -c 'import openai; print(openai.__version__)' 2>/dev/null)"
[[ "$ov" == "$OPENAI_VERSION" ]] && ok "openai $ov in the venv" || fail "the venv has openai '$ov', not $OPENAI_VERSION"
t0="$(now)"
py="$(env -u OPENAI_API_KEY -u OPENAI_BASE_URL perl -e 'alarm shift; exec @ARGV' -- 300 "$VENV/bin/python" - "$API" "$MODEL_KEY" "$Q" 2>&1 <<'EOF'
import sys
from openai import OpenAI
client = OpenAI(base_url=sys.argv[1], api_key="lm-studio")
reply = client.chat.completions.create(model=sys.argv[2], messages=[{"role": "user", "content": sys.argv[3]}], temperature=0)
print(reply.choices[0].message.content)
EOF
)"
took="$(since "$t0")"
[[ "$py" == *42* ]] && ok "the OpenAI Python client, base_url $API: 42 ($took s)" ||
  fail "Python client: '$(echo "$py" | tail -n 2 | tr '\n' ' ' | cut -c1-160 | mask)'"

who="$(limit 30 "$LMS" whoami 2>&1 < /dev/null)"
[[ "$who" == *[Nn]ot* ]] && ok "no LM Studio account logged in" || fail "lms whoami shows a login"
agents="$(ls "$HOME/Library/LaunchAgents" 2>/dev/null | grep -i -E 'lmstudio|llmster|elementlabs' || true)"
[[ -z "$agents" ]] && ok "no login item or LaunchAgent" || fail "a LaunchAgent was added: $agents"

echo "ALL CHECKS PASSED"
