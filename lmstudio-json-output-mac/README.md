> **Run It Yourself:** Prompt or schema for local AI JSON on a Mac: LM Studio's schema, 12/12
>
> [The commands, in order](docs/commands.md) · [What it builds](docs/architecture.html) · [References](docs/references.md)

# Valid JSON from a local model on your Mac (LM Studio, part 4): Run It Yourself

Companion files for the Run It Yourself video (its link is added here once it is published).

Part 3 put LM Studio's OpenAI-compatible server on `localhost:1234` and called it from the OpenAI Python client.
This part asks the same server for data instead of prose: the fields of an invoice, as JSON your code can use. It
sends 12 invented invoices twice, once with a plain "reply in JSON" prompt and once with the same prompt plus a JSON
schema in `response_format`, and counts how many replies parse, match the schema and have the right values.

## Requirements
- A Mac with Apple silicon, macOS 14 or newer, 16 GB of memory recommended (LM Studio's system requirements).
- About 12 GB of free disk while installed: llmster about 4 GB, Granite 4.1 3B 2.1 GB, Granite 4.1 8B 5.35 GB, the
  venv well under 1 GB. The scripts always leave 10 GB free.
- Python 3.10 or newer for the OpenAI client (macOS's own `python3` is 3.9), e.g. Homebrew's `python@3.14`. The
  scripts install no Python.
- No account, no login, no API key. The server listens on 127.0.0.1 only.

## Steps
- **Install:** `./install.sh` (engine, lms, both models, `.venv` with `openai` and `jsonschema`, the server).
  `MODELS=3b ./install.sh` skips the 8B.
- **One invoice, plain prompt:** `python plain.py invoices/inv-01.txt` prints the reply and whether `json.loads` takes it.
- **One invoice, with the schema:** `python schema.py invoices/inv-01.txt`. `diff plain.py schema.py` shows the
  only change: the schema is read from `schema.json` and passed as
  `response_format={"type": "json_schema", "json_schema": {"name": "invoice", "strict": True, "schema": schema}}`.
- **The scoreboard:** `python scoreboard.py` (the 3B), `python scoreboard.py --model ibm/granite-4.1-8b`. Every
  request and reply is logged to `runs/<model>-<time>.jsonl`.
- **Check:** `./verify.sh` (the engine, the server on localhost only, both models, the venv, and one invoice through
  the schema path: it must parse, match `schema.json` and have the right values). Prints `ALL CHECKS PASSED`.
- **Remove:** `./uninstall.sh` (the server, the engine, `~/.lmstudio` with both models, the PATH lines, `.venv`,
  `runs/`). The invoices, the schema, the prompt and the scripts stay.

## What's in this folder
- `invoices/inv-01.txt` … `inv-12.txt`: invented invoices (no real company or person; example.com and .test
  addresses), in USD, EUR, GBP and INR, with different date formats, decimal styles, tax, a discount and a deposit.
  `invoices/truth.json` holds the right values; `invoices/check.txt` is the one verify.sh uses.
- `prompt.txt`: the prompt both modes send. It names every field: the schema constrains the reply, but llama.cpp
  never shows it to the model, so the prompt still has to say what each field means.
- `schema.json`: the JSON schema, inline (no `$ref`), every field required, no extra keys, the currency as an enum and
  the date as an anchored `YYYY-MM-DD` pattern. The same dict goes to `response_format` and to `jsonschema`.

## What the schema guarantees, and what it doesn't
The engine constrains the tokens the model can produce (llama.cpp's grammar for GGUF models), so the reply has the
schema's shape. The values can still be wrong (a misread total, a subtotal taken for the amount due): check them
against something you trust. LM Studio's docs also warn that models below 7B parameters may not handle structured
output; the 3B and 8B rows of the scoreboard measure that on one Mac.

## Licence
LM Studio (llmster) is free for personal and internal business use and closed source; hosting it or reselling it as
a service isn't allowed (lmstudio.ai/app-terms, version 23 Aug 2026, read 1 Dec 2026). The `lms` CLI is MIT, the
`openai` client Apache 2.0, `jsonschema` and its dependencies MIT, llama.cpp MIT, the Granite 4.1 models Apache 2.0.
Pulling fields out of your own invoices on your own Mac is internal use.

## Backups and updates
Nothing here holds data worth backing up: the models download again, and the invoices are invented. To move to a
newer llmster, change `LLMSTER_VERSION` in `lib/state.sh` and run `./install.sh` again (it stays on the tested version
otherwise). Update the Python packages by changing the pins in `requirements.txt`.

Tested on: Mac mini M4, 16 GB, macOS 26.5.2, 1 Dec 2026 · llmster 0.1.2-1 · lms commit 138dcff · llama.cpp runtime
2.84.0 · Granite 4.1 3B and 8B GGUF Q4_K_M · Python 3.14.4 · openai 3.57.0 · jsonschema 4.26.0. Two clean installs,
`./verify.sh` passed both times; the scoreboard (temperature 0, seed 42) gave the same replies both times: the 8B 0 of
12 parsed with the plain prompt (every reply in a ``` code fence) and 12 of 12 with the schema; the 3B 12 of 12 both
ways on these invoices.

## Files
- `install.sh`
- `lib/state.sh`
- `uninstall.sh`
- `verify.sh`

Run the scripts at your own risk and read them first. They were tested on the Mac and versions above; yours may differ.
