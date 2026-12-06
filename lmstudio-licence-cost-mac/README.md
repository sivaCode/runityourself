> **Run It Yourself:** Free at work, closed code: local AI on a Mac with LM Studio
>
> [The commands, in order](docs/commands.md) · [What it builds](docs/architecture.html) · [References](docs/references.md)

# What a local model's job costs, and what LM Studio's licence allows (LM Studio, part 5): Run It Yourself

Companion files for the Run It Yourself video (its link is added here once it is published).

Parts 1-4 installed LM Studio's headless engine (llmster) and the `lms` CLI, served IBM Granite 4.1 3B on
`localhost:1234`, and pulled the fields out of 12 invented invoices as JSON with a schema. This part prices that
job. `cost.py` runs part 4's extraction again, adds up the token counts the server reports in each reply's `usage`,
and multiplies them by OpenAI's API list prices, captured on 2 Dec 2026. ChatGPT Plus is a flat-rate chat app, so it
gets its own line, with the API bill that would reach Plus's yearly cost. The two are never added together.

## Requirements
- A Mac with Apple silicon, macOS 14 or newer, 16 GB of memory recommended (LM Studio's system requirements).
- About 7 GB of free disk while installed: llmster about 4 GB, Granite 4.1 3B 2.1 GB, the venv well under 1 GB. The
  scripts always leave 10 GB free, so they ask for about 18 GB free before they start.
- Python 3.10 or newer for the OpenAI client (macOS's own `python3` is 3.9), e.g. Homebrew's `python@3.14`. The
  scripts install no Python.
- No account, no login, no API key: nothing here calls OpenAI. The server listens on 127.0.0.1 only.

## Steps
- **Install:** `./install.sh` (engine, lms, the 3B, `.venv` with `openai` and `jsonschema`, the server). This is
  where part 4 ended. `MODELS="3b 8b" ./install.sh` adds part 4's 8B.
- **Price the job:** `python cost.py` (with `.venv` active). It prints each invoice's input and output tokens, the
  totals, what those tokens would cost on `gpt-6-luna` and `gpt-6.2-sol`, ChatGPT Plus's 12 monthly payments, and how
  many invoices a year would bring each API bill to that amount. `python cost.py --per-day 500` changes the volume
  assumption on the last line (default 100 invoices a day). Every request's counts go to `runs/cost-<time>.jsonl`.
- **Check:** `./verify.sh` (the engine, the server on localhost only, the model, the venv, one invoice through the
  schema path with its token usage, and cost.py's arithmetic on numbers worked out by hand). Prints
  `ALL CHECKS PASSED`.
- **Remove:** `./uninstall.sh` (the server, the engine, `~/.lmstudio` with the models, the PATH lines, `.venv`,
  `runs/`). The invoices, the schema, the prompt and the scripts stay.

## The prices, and why the figure is an estimate
- `PRICES` in `cost.py`: gpt-6-luna $0.10 input / $0.50 output per 1M tokens, gpt-6.2-sol $2.00 / $10.00 (Standard,
  OpenAI's model pages and pricing page, 2 Dec 2026). OpenAI's model guide suggests Luna for "small, repeatable tasks"
  such as extracting fields; Sol is the model it suggests starting with for most API work. Prices change: edit
  `PRICES` with today's numbers.
- ChatGPT Plus: $20 a month, billed monthly. OpenAI offers no annual Plus plan, so a year is 12 × $20 = $240. Plus
  doesn't include API usage.
- The token counts come from Granite's tokenizer. OpenAI's models count the same text their own way, and their
  reasoning tokens are billed as output: the API figure assumes reasoning effort is off. Read it as an order of
  magnitude, not a quote.
- The Mac isn't counted as a cost: these files are for a Mac you already own. Electricity isn't counted either.

## Licence
- **LM Studio (the app and llmster): proprietary, free for personal and internal business use.** LM Studio Desktop
  App Terms of Service, version 23 Aug 2026 (lmstudio.ai/app-terms, read 2 Dec 2026). A business may run it on its
  own Macs and serve the local API to its own scripts and tools. It may not offer it to others as a hosted service
  (SaaS, ASP, service bureau), resell, sublicense or redistribute it, or modify or reverse-engineer it. The terms can
  change: read them for your own case. This isn't legal advice.
- **MIT:** the `lms` CLI, lmstudio-js, lmstudio-python, mlx-engine, upstream llama.cpp. The MIT line at the top of
  LM Studio's `install.sh` covers that script, not the llmster it downloads.
- **Compare:** Ollama is MIT, its desktop app source included since 4 Nov 2025. Ollama Cloud is a separate, paid
  service.
- Also used: the `openai` client (Apache 2.0), `jsonschema` and its dependencies (MIT), Granite 4.1 models (Apache
  2.0: a model's licence is separate from the runner's).
- Pulling fields out of your own invoices on your own Mac is internal use. A paid "extract your invoices" service
  built on llmster is what the terms rule out.

## Backups and updates
Nothing here holds data worth backing up: the model downloads again, and the invoices are invented. To move to a
newer llmster, change `LLMSTER_VERSION` in `lib/state.sh` and run `./install.sh` again (it stays on the tested version
otherwise). Update the Python packages by changing the pins in `requirements.txt`, and the prices in `cost.py`.

Tested on: an M4 Mac with 16 GB, macOS 26.5.2, 5 Dec 2026. There were two clean passes, with `./uninstall.sh`
between them, and `./verify.sh` passed all 20 checks both times. Versions: llmster 0.1.2-1, llama.cpp runtime 2.84.0,
Granite 4.1 3B GGUF Q4_K_M (2.10 GB), Python 3.14.4, openai 3.57.0, jsonschema 4.26.0. `./install.sh` took
3.2 minutes when the model downloaded at full speed (one pass took 19.8 minutes because the download was slow).
Installed, it used about 6.6 GB of disk, and with the model loaded about 1.8 GB of memory (Activity Monitor). `python cost.py`
counted 3,543 input and 1,571 output tokens for the 12 invoices, the same in every run, with all 12 values right, at
3.7-4.2 s an invoice. At the prices captured on 2 Dec 2026 that is $0.001140 on gpt-6-luna and $0.022796 on
gpt-6.2-sol.

## Files
- `install.sh`
- `lib/state.sh`
- `uninstall.sh`
- `verify.sh`

Run the scripts at your own risk and read them first. They were tested on the Mac and versions above; yours may differ.
