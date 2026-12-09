> **Run It Yourself:** Score a local LLM before you fine-tune it: 76/100 with mlx-lm on a Mac
>
> [The commands, in order](docs/commands.md) · [What it builds](docs/architecture.html) · [References](docs/references.md)

# mlx-lm baseline: how often does a plain small model get notes-to-JSON right? (Run It Yourself)

Companion files for the Run It Yourself video (its link is added here once it is published).

The second video in the playlist "LoRA fine-tuning on your Mac, in order", after the one on what a LoRA is. Before
training anything, this measures the plain model the playlist starts from, Qwen3-1.7B, on one job: turning 20 short,
messy purchase notes (every amount in US dollars) into JSON with five fields (vendor, date, amount, payment, items).
It prints two numbers: how many replies are **valid JSON without a schema**, and the **field accuracy** (right fields
out of 100). That is the score the training videos later in this playlist have to beat.

Measured on 8 Dec 2026: **20/20 valid JSON, 76/100 fields right** (vendor 18/20, date 2/20, amount 20/20, payment
16/20, items 20/20), the same reply for every note in every run. Most misses are dates: the prompt asks for
`YYYY-MM-DD`, and in 18 of 20 replies the model copied the note's own way of writing the date (`11/14`, `10-09`) instead.

## Requirements
- A Mac with Apple silicon and macOS 14 or newer (tested on a Mac mini M4, 16 GB, macOS 26.5.2).
- A native Python 3.11 or newer. macOS's own `python3` is 3.9, too old; Homebrew's works: `brew install python@3.14`.
- About 4.3 GB of disk: 3.46 GB for the model, 0.74 GB for the Python environment. The scripts keep 20 GB free.
- An internet connection for the install. No account, no API key, no Hugging Face sign-in.

## Steps
```sh
./install.sh                    # venv in ./.venv with mlx-lm 0.32.2 + mlx 0.32.5, and the model (1.5 min on a fast line; the 3.46 GB download sets the time)
source .venv/bin/activate
cat prompt.txt notes/note-09.txt | mlx_lm.generate --model mlx-community/Qwen3-1.7B-bf16 \
  --max-tokens 1024 --chat-template-config '{"enable_thinking": false}' --prompt -
python baseline.py              # all 20 notes, then the two numbers (about 50 s)
python baseline.py --show note-09   # one reply next to the right answer
./verify.sh                     # prints ALL CHECKS PASSED
./uninstall.sh                  # removes ./.venv, ./runs and the model
```

- Always pass `--model`: without it, `mlx_lm.generate` downloads a different default model (Llama 3.2 3B).
- `--max-tokens` defaults to 100, which can cut a reply off; 1024 leaves room.
- Qwen3 "thinks" before it answers unless the chat template is told not to. Thinking stays **off** in every video of
  this playlist (`enable_thinking: false`): a `<think>` block in front of the JSON would make every reply fail to parse.
- Decoding is greedy (temperature 0, mlx-lm's default), so a run gives the same replies every time.

## What's in this folder
- `notes/`: the 20 test notes, `answers.json` with the right answers, the scoring rules (`notes/README.md`), a check
  note only `verify.sh` uses, and `SHA256SUMS`. The notes are invented (companies, people, `example.com` addresses).
- `prompt.txt`: the instructions the model gets in front of each note.
- `baseline.py`: runs the model on every note and scores it; every reply is kept in `runs/baseline-<time>.jsonl`.
- `requirements.txt`: every Python package, pinned. `lib/common.sh`: the versions and paths the scripts share.

To try it on your own job, write your notes and answers in the same shape, change `prompt.txt` and the fields in
`baseline.py`, and keep the scoring rules fixed before the first run.

## What the scripts change
- `./.venv/` (the Python environment) and `./runs/` (the logs), in this folder.
- `~/.cache/huggingface/hub/models--mlx-community--Qwen3-1.7B-bf16` (the model). Nothing else in your Hugging Face
  cache is touched. If the model was already there before `install.sh`, `uninstall.sh` leaves it.
- No server, no login item, no background service: the model runs only while a command runs.

## Licences
- **mlx-lm: MIT** (Copyright © 2023 Apple Inc.). A business may use, change, ship and sell it if it keeps the copyright
  and permission notice. No warranty. https://github.com/ml-explore/mlx-lm/blob/main/LICENSE (read 7 Dec 2026)
- **Qwen3-1.7B: Apache 2.0** (Alibaba Cloud). Commercial use and fine-tuning are allowed if you include the licence,
  mark changed files and keep the notices; the Qwen name only to say where the model came from. The MLX build
  (mlx-community/Qwen3-1.7B-bf16) is a straight conversion under the same licence.
  https://huggingface.co/Qwen/Qwen3-1.7B (read 7 Dec 2026)
- The test notes, prompt and scripts in this folder are published under this repository's licence.

## Backups and updates
- Nothing here needs a backup: `runs/` holds logs, and the model can be downloaded again.
- Don't update while following the playlist. The training videos later in it compare against this baseline, so
  they use the same mlx-lm, mlx and model commit. `install.sh` refuses a model whose commit isn't `9cd6692`. To move to newer versions, change
  `lib/common.sh` and `requirements.txt` and measure the baseline again.

Tested on: Mac mini (M4, 16 GB), macOS 26.5.2, Python 3.14.4, mlx-lm 0.32.2, mlx 0.32.5, transformers 5.26.0,
huggingface_hub 2.6.0, mlx-community/Qwen3-1.7B-bf16 at commit 9cd6692 (7 Dec 2026; test notes v2, 8 Dec 2026).

## Files
- `install.sh`
- `lib/common.sh`
- `uninstall.sh`
- `verify.sh`

Run the scripts at your own risk and read them first. They were tested on the Mac and versions above; yours may differ.
