# The commands, in order

1.56 s for a local AI answer from Python: LM Studio on a Mac mini: every command the video runs, by chapter. `install.sh` does the same with checks; `uninstall.sh` undoes it.

### Start the server

```sh
lms server start
lms server status
lms ps
```

### Call it with curl

```sh
curl -s http://localhost:1234/v1/models
curl -s http://localhost:1234/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"ibm/granite-4.1-3b","messages":[{"role":"user","content":"In one sentence, what is an API?"}]}'
lms ps
```

### Python for the client

```sh
python3 --version
python3.14 --version
python3.14 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
```

### Three lines of Python

```sh
cat ask.py
time python ask.py
```

### Watch every request

```sh
lms log stream --source model --filter input,output
python ask.py
```

### Unload when idle

```sh
lms unload --all
curl -s http://localhost:1234/v1/chat/completions -H "Content-Type: application/json" -d '{"model":"ibm/granite-4.1-3b","messages":[{"role":"user","content":"In one sentence, what is an API?"}],"ttl":60}'
lms ps
sleep 65
lms ps
```

### Verify

```sh
./verify.sh
```
