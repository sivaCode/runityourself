> **Run It Yourself:** 1.56 s for a local AI answer from Python: LM Studio on a Mac mini
>
> [The commands, in order](docs/commands.md) · [What it builds](docs/architecture.html) · [References](docs/references.md)

# LM Studio as a local AI API on your Mac (part 3): Run It Yourself

Companion files for the Run It Yourself video (its link is added here once it is published).

LM Studio's headless engine (llmster) and its `lms` CLI run a local server that speaks the OpenAI API. Your own code
calls a model on your Mac with the same OpenAI client it would use for the cloud: you change the `base_url`, and the
key is a placeholder. No account, no bill, and the prompts never leave the Mac. This folder installs it, checks it,
and removes it again.

## Requirements
- Apple silicon Mac, macOS 14 or newer, 16 GB of RAM recommended (LM Studio's system requirements)
- About 7 GB of free disk on top of 10 GB that the scripts always leave free (llmster ~4 GB, the model 2.1 GB,
  the venv ~60 MB)
- Python 3.10 or newer for the OpenAI client. macOS's own `python3` is 3.9, which is too old: pip would quietly
  install an old openai 2.x instead. Homebrew's works: `brew install python@3.14`. install.sh installs no Python.
- If you followed parts 1 and 2, you already have llmster, lms and IBM Granite 4.1 3B (GGUF); install.sh skips them.

## Install, check, remove
```sh
./install.sh      # llmster + lms (official installer), Granite 4.1 3B GGUF, ./.venv with openai 3.57.0, server on localhost:1234
./verify.sh       # 17 real checks; prints ALL CHECKS PASSED
./uninstall.sh    # stops the server and engine, removes ~/.lmstudio, the PATH lines and ./.venv
```

## The steps from the video
```sh
lms server start                       # Success! Server is now running on port 1234
lms server status
lms ps                                 # nothing loaded yet
curl -s http://localhost:1234/v1/models
curl -s http://localhost:1234/v1/chat/completions -H "Content-Type: application/json" \
  -d '{"model":"ibm/granite-4.1-3b","messages":[{"role":"user","content":"In one sentence, what is an API?"}]}'
lms ps                                 # the request loaded the model by itself (just-in-time loading)
python3.14 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt        # openai 3.57.0 and its dependencies, pinned
time python ask.py                     # the three lines in ask.py, answered by your Mac
lms log stream --source model --filter input,output   # in a second terminal: every prompt and reply, live (Ctrl-C ends it)
lms unload --all
curl … -d '{…, "ttl": 60}'             # load on demand, and unload after 60 idle seconds
lms ps                                 # TTL column: 60s / 1m, counting down; a minute later: no models loaded
./verify.sh
```
`ask.py`:
```python
from openai import OpenAI
client = OpenAI(base_url="http://localhost:1234/v1", api_key="lm-studio")
reply = client.chat.completions.create(model="ibm/granite-4.1-3b", messages=[{"role": "user", "content": "In one sentence, what is an API?"}])
print(reply.choices[0].message.content)
```
The client refuses to start without a key, so `api_key` is a placeholder: this server doesn't check keys. Passing
it explicitly also means a real `OPENAI_API_KEY` in your shell is never sent anywhere.

## Safety
- The server listens on **127.0.0.1 only** (lms's default). Don't start it with `--bind 0.0.0.0`: anyone on your
  network could use it, with no password. The headless CLI has no way to switch API tokens on (that's a desktop-app
  setting), so localhost is the protection. Don't use `--cors` either: any website you visit could then call it.
- Leave `LMS_SERVER_HOST` unset (lms reads it when no `--bind` is given); install.sh refuses another value.

## Licence
- **LM Studio (llmster) is not open source.** It's free for personal and internal business use under the LM Studio
  app terms (version 23 Aug 2026, read 23 Nov 2026: https://lmstudio.ai/app-terms). Your own scripts and your
  company's internal tools may call it; hosting it as a paid service or reselling it isn't allowed.
- The `lms` CLI is MIT (https://github.com/lmstudio-ai/lms). The `openai` Python package is Apache 2.0
  (https://github.com/openai/openai-python). IBM Granite 4.1 3B is Apache 2.0.

## Backups and updates
- Nothing here holds data worth a backup: the model downloads again, and ask.py is three lines. Keep your own code in
  your own repository.
- Updates: install.sh is pinned (llmster 0.1.1-2, openai 3.57.0). If the official installer gives a newer llmster
  (on 27 Nov 2026 it gives 0.1.2-1), install.sh says so and still installs the tested 0.1.1-2 through that same
  installer, which checks the download's SHA-512. To move up, read the release notes, then change `LLMSTER_VERSION`
  in lib/state.sh. To try a newer
  openai, change requirements.txt and run `./install.sh` again.

Tested on: Mac mini M4 (Mac16,10), 16 GB, macOS 26.5.2, 23 Nov 2026: llmster 0.1.1-2, lms CLI commit 138dcff,
llama.cpp runtime 2.73.0, IBM Granite 4.1 3B GGUF Q4_K_M, Python 3.14.4 (Homebrew), openai 3.57.0. Two clean passes
of install, verify and uninstall; numbers in the video come from those logs.

## Files
- `install.sh`
- `lib/state.sh`
- `uninstall.sh`
- `verify.sh`

Run the scripts at your own risk and read them first. They were tested on the Mac and versions above; yours may differ.
