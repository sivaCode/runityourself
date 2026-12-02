# The commands, in order

Prompt or schema for local AI JSON on a Mac: LM Studio's schema, 12/12: every command the video runs, by chapter. `install.sh` does the same with checks; `uninstall.sh` undoes it.

### Two models on disk

```sh
lms server status
lms ls
source .venv/bin/activate
```

### The invented invoice

```sh
cat invoices/inv-03.txt
cat prompt.txt
```

### Plain prompt, two models

```sh
python plain.py invoices/inv-03.txt
python plain.py invoices/inv-03.txt ibm/granite-4.1-8b
curl -s http://localhost:1234/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"ibm/granite-4.1-3b","messages":[{"role":"user","content":"Reply in JSON."}],"response_format":{"type":"json_object"}}'
```

### Add a JSON schema

```sh
pip install -r requirements.txt
cat schema.json
diff plain.py schema.py
python schema.py invoices/inv-03.txt ibm/granite-4.1-8b
```

### Twelve invoices, scored

```sh
python scoreboard.py --model ibm/granite-4.1-8b
lms ps
```

### The 3B, and a verdict

```sh
python scoreboard.py
```

### Verify

```sh
./verify.sh
```
