#!/bin/bash
# Check LM Studio's local server (llmster + lms), the course model, the Python client, the structured-output path and
# the token counts cost.py prices. Every check is real: the files, a new shell's PATH, the running engine and server,
# the port bound to this Mac only, the model list, one answer through curl, one invented invoice through the official
# OpenAI Python client with the JSON schema in response_format (the reply must parse, match schema.json and have the
# right values, and the server must report its token usage), cost.py's arithmetic on known numbers, and what must NOT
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
gg="$(selected_gguf)"
[[ "$gg" == "$LLAMA_ALIAS" ]] && ok "GGUF runtime selected: llama.cpp@$LLAMA_RUNTIME (the tested one)" ||
  fail "the selected GGUF runtime is '${gg:-none}', not llama.cpp@$LLAMA_RUNTIME (./install.sh selects it)"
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
k="$MODEL_KEY"
[[ "$models" == *"\"id\": \"$k\""* || "$models" == *"\"id\":\"$k\""* ]] || fail "GET /v1/models doesn't list $k: $(echo "$models" | head -c 200 | mask)"
ok "GET /v1/models lists $MODEL_KEY ($(since "$t0") s)"
t0="$(now)"
body="{\"model\":\"$MODEL_KEY\",\"messages\":[{\"role\":\"user\",\"content\":\"$Q\"}],\"temperature\":0}"
answer="$(limit 300 curl -fsS "$API/chat/completions" -H "Content-Type: application/json" -d "$body" 2>&1)"
took="$(since "$t0")"
content="$(printf '%s' "$answer" | plutil -extract choices.0.message.content raw -o - - 2>/dev/null)"
[[ "$content" == *42* ]] && ok "POST /v1/chat/completions with curl: 17 + 25 = 42 ($took s)" ||
  fail "curl chat: the answer wasn't 42: '$(echo "${content:-$answer}" | tr '\n' ' ' | cut -c1-120 | mask)'"

# The Python environment
pyv="$("$VENV/bin/python" -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])' 2>/dev/null)"
[[ -n "$pyv" ]] && "$VENV/bin/python" -c 'import sys; sys.exit(sys.version_info < (3, 10))' &&
  ok "venv Python $pyv (3.10 or newer)" || fail "no ./.venv with Python 3.10+ (./install.sh)"
ov="$("$VENV/bin/python" -c 'import openai; print(openai.__version__)' 2>/dev/null)"
jv="$("$VENV/bin/python" -c 'from importlib.metadata import version; print(version("jsonschema"))' 2>/dev/null)"
[[ "$ov" == "$OPENAI_VERSION" && "$jv" == "$JSONSCHEMA_VERSION" ]] && ok "openai $ov and jsonschema $jv in the venv" ||
  fail "the venv has openai '$ov' and jsonschema '$jv', not $OPENAI_VERSION and $JSONSCHEMA_VERSION (pip install -r requirements.txt)"

# The files of this part: the invented invoices, their right values, the prompt and a valid JSON schema
cd "$HERE" || fail "can't enter this folder"
inv="$(ls invoices/inv-*.txt 2>/dev/null | wc -l | tr -d ' ')"
sch="$("$VENV/bin/python" -c 'import json, jsonschema; s = json.load(open("schema.json")); jsonschema.Draft202012Validator.check_schema(s); t = json.load(open("invoices/truth.json")); print(len([k for k in t if k.startswith("inv-")]))' 2>&1)"
[[ "$inv" -ge 10 && "$sch" == "$inv" && -s prompt.txt ]] && ok "$inv invented invoices with their right values, prompt.txt, schema.json (a valid Draft 2020-12 schema)" ||
  fail "invoices/schema/prompt: $inv invoices, truth/schema check '$(echo "$sch" | tail -n 1 | cut -c1-120 | mask)'"

# The real task: one invoice through the OpenAI client with the schema in response_format, checked three ways
t0="$(now)"
py="$(env -u OPENAI_API_KEY -u OPENAI_BASE_URL perl -e 'alarm shift; exec @ARGV' -- 300 "$VENV/bin/python" - "$API" "$MODEL_KEY" 2>&1 <<'EOF'
import json, sys, jsonschema
from openai import OpenAI
client = OpenAI(base_url=sys.argv[1], api_key="lm-studio")
schema = json.load(open("schema.json"))
truth = json.load(open("invoices/truth.json"))["check"]
reply = client.chat.completions.create(
    model=sys.argv[2], temperature=0, seed=42, max_tokens=1024,
    messages=[{"role": "user", "content": open("prompt.txt").read() + open("invoices/check.txt").read()}],
    response_format={"type": "json_schema", "json_schema": {"name": "invoice", "strict": True, "schema": schema}})
data = json.loads(reply.choices[0].message.content)
jsonschema.validate(data, schema)
got = (data["vendor"].strip().casefold(), data["invoice_date"], data["currency"], round(data["total"], 2), len(data["line_items"]))
want = (truth["vendor"].casefold(), truth["invoice_date"], truth["currency"], truth["total"], truth["line_items"])
print("values right" if got == want else f"values differ: {got}")
u = reply.usage
print(f"usage {u.prompt_tokens} {u.completion_tokens}" if u and u.prompt_tokens > 0 and u.completion_tokens > 0 else f"no usage: {u}")
EOF
)"
took="$(since "$t0")"
[[ "$(echo "$py" | head -n 1)" == "values right" ]] && ok "structured output, Python client: parses, matches schema.json, values right ($took s)" ||
  fail "structured output: '$(echo "$py" | tail -n 2 | tr '\n' ' ' | cut -c1-160 | mask)'"
u="$(echo "$py" | sed -n 's/^usage //p')"
[[ -n "$u" ]] && ok "the server reports token usage per reply: ${u% *} prompt + ${u#* } completion tokens" ||
  fail "the reply has no usage token counts (cost.py needs them): '$(echo "$py" | tail -n 1 | cut -c1-160)'"

# cost.py's arithmetic on numbers worked out by hand (no request): part 4's 3B schema run, 3,543 + 1,571 tokens
c="$(cd "$HERE" && "$VENV/bin/python" cost.py --selftest 2>&1 | tail -n 1)"
[[ "$c" == "selftest ok" ]] && ok "cost.py arithmetic: 3,543 in + 1,571 out = \$0.001140 at \$0.10/\$0.50 per 1M" ||
  fail "cost.py --selftest: '$(echo "$c" | cut -c1-160 | mask)'"

who="$(limit 30 "$LMS" whoami 2>&1 < /dev/null)"
[[ "$who" == *[Nn]ot* ]] && ok "no LM Studio account logged in" || fail "lms whoami shows a login"
agents="$(ls "$HOME/Library/LaunchAgents" 2>/dev/null | grep -i -E 'lmstudio|llmster|elementlabs' || true)"
[[ -z "$agents" ]] && ok "no login item or LaunchAgent" || fail "a LaunchAgent was added: $agents"

echo "ALL CHECKS PASSED"
