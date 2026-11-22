> **Run It Yourself:** Faster local AI on your 16 GB Mac with LM Studio: one format won
>
> [The commands, in order](docs/commands.md) · [What it builds](docs/architecture.html) · [References](docs/references.md)

# MLX vs GGUF on a Mac with LM Studio, from the terminal (Run It Yourself, LM Studio course part 2)

Companion files for the Run It Yourself video (its link is added here once it is published).

The same small model, **IBM Granite 4.1 3B**, downloaded twice with LM Studio's `lms` CLI: once as **GGUF** (run by
the llama.cpp engine) and once as **MLX** (run by Apple's MLX engine, Apple silicon only). Both are loaded the same
way, measured the same way, and you keep the faster one. Part 1 (llmster + lms, no desktop app) is the starting
point; `./install.sh` sets that up too if you skipped it. No desktop app, no account, no login.

- **Requirements:** a Mac with Apple silicon (M1 or newer; MLX doesn't run on Intel Macs), macOS 14 or newer, 16 GB
  of memory recommended, about 8.5 GB of disk while both models are there (about 4 GB for llmster, 2.10 GB for the
  GGUF build, 2.13 GB for the MLX build). The scripts keep 20 GB free and stop if there isn't room. Run the terminal
  natively, not under Rosetta.
- **Install:** `./install.sh` runs LM Studio's official installer (after checking it still installs the tested
  llmster version), starts the engine with `lms daemon up`, waits until `lms runtime ls` lists both engines, and
  downloads both builds:
  - GGUF: `lms get ibm/granite-4.1-3b -y` (LM Studio's catalog picks `lmstudio-community/granite-4.1-3b-GGUF`, Q4_K_M)
  - MLX: `lms get https://huggingface.co/mlx-community/granite-4.1-3b-4bit -y`. The catalog has no MLX build of
    this model (`--mlx` finds nothing), and the short name `mlx-community/granite-4.1-3b-4bit` is read as an LM
    Studio Hub name and fails, so use the full Hugging Face address.
  - `MODELS=gguf ./install.sh` stops where part 1 ended (GGUF only).
- **Compare them by hand** (in a new terminal, or after `export PATH="$HOME/.lmstudio/bin:$PATH"`):
  ```
  lms runtime ls                                   # llama.cpp (GGUF) and mlx-llm (MLX)
  lms ls                                           # ibm/granite-4.1-3b (GGUF), mlx-community/granite-4.1-3b (MLX)
  lms unload --all
  lms load ibm/granite-4.1-3b -c 4096 --parallel 1 --identifier granite-gguf -y
  lms ps                                           # CONTEXT 4096, PARALLEL 1
  lms chat granite-gguf --dont-fetch-catalog --stats -p "In exactly 8 numbered sentences, explain how the gears on a bicycle work."
  lms unload --all
  lms load mlx-community/granite-4.1-3b -c 4096 --parallel 1 --identifier granite-mlx -y
  lms chat granite-mlx --dont-fetch-catalog --stats -p "In exactly 8 numbered sentences, explain how the gears on a bicycle work."
  ```
  `--stats` prints Tokens/Second (how fast it writes) and Time to First Token (how soon it starts). `lms ps` shows
  the model's file size in its SIZE column, not the memory it uses.
- **Benchmark:** `./bench.sh` does the comparison properly: each model loaded alone at context 4096 with one
  parallel slot, one warm-up run that isn't counted, then 3 counted runs of a short prompt and of a long one
  (`bench/long.txt`, about 700 tokens), and the medians side by side. `./bench.sh mlx gguf` runs MLX first;
  `RUNS=5 ./bench.sh` counts 5 runs. It takes about 1.5 minutes on an M4. Post your Mac's numbers (chip, memory,
  both lines) under the video.
- **Keep the faster one:** lms has no command to delete a model (yet), so delete its folder: unload it first
  (`lms unload --all`), then `rm -r ~/.lmstudio/models/mlx-community` (the MLX build) or
  `rm -r ~/.lmstudio/models/lmstudio-community` (the GGUF build). `lms ls` drops it a few seconds later.
- **Check:** `./verify.sh` (CPU and OS, the files, the PATH line, the engine, both runtimes, whichever builds are on
  disk, each one loaded at context 4096 and answering 17 + 25, no network port open to other machines, no login, no
  login item). It passes with both builds or with only the one you kept.
- **Remove:** `./uninstall.sh` unloads the models, stops the engine and deletes `~/.lmstudio` (llmster, lms **and
  every model you downloaded**), `~/.lmstudio-home-pointer` and the two PATH lines the installer added to
  `~/.zshrc`. A profile that was there before is left exactly as it was; one the installer created is deleted.
- **What the install changes:** `~/.lmstudio/` (`bin/lms`, `llmster/0.1.1-2/`, `extensions/` with both engines,
  `models/`, `.internal/`), `~/.lmstudio-home-pointer`, and two lines at the end of `~/.zshrc`. No login item,
  LaunchAgent or background service: the engine runs until `lms daemon down`, a log-out or a restart.
- **Licence:**
  - **The two engines are open source, MIT:** LM Studio's MLX engine (https://github.com/lmstudio-ai/mlx-engine),
    Apple's MLX (https://github.com/ml-explore/mlx) and llama.cpp (https://github.com/ggml-org/llama.cpp).
  - **LM Studio / llmster around them: proprietary, closed source**, under LM Studio's terms
    (https://lmstudio.ai/app-terms, version 23 Aug 2026, read 21 Nov 2026). Free for personal and internal business
    use. Not allowed: offering it to others as a hosted service, reselling or redistributing it, modifying or
    reverse-engineering it. **lms (the CLI): MIT** (https://github.com/lmstudio-ai/lms).
  - **The model:** Granite 4.1 3B is Apache 2.0, in both builds.
- **Fair comparison, plainly:** the two files are about the same size (2.10 vs 2.13 GB, about 4.9 and 5.0 bits per
  weight) but not the same compression: Q4_K_M mixes 4- and 6-bit parts, MLX 4bit uses one 4-bit scheme with a
  scale per 32 weights. The benchmark measures speed only, not answer quality. Results are for this model on this
  Mac; a bigger model or another chip can come out differently.
- **Backups:** nothing to back up but the models, and they can be downloaded again (`lms get`). Chats with `lms chat`
  aren't saved.
- **Updates:** `lms daemon down`, `lms daemon update`, `lms daemon up`; `lms runtime update` updates the engines.
  The scripts pin llmster 0.1.1-2: when the installer moves to a new version, `install.sh` stops and says so. A
  runtime update can change the speeds, so note `lms runtime ls` next to your numbers.
- **Safety:** this setup opens no network port to other machines and never runs `lms server start`. If you start the
  API server later, keep it on this Mac (localhost) and don't bind it to `0.0.0.0`: its authentication is off by
  default.

Tested on: Mac mini M4 (Mac16,10), 16 GB, macOS 26.5.2; llmster 0.1.1-2, lms CLI commit 138dcff, runtimes
llama.cpp 2.73.0 and mlx-llm 1.14.0; ibm/granite-4.1-3b (GGUF Q4_K_M) and mlx-community/granite-4.1-3b-4bit (MLX),
21 Nov 2026.

## Files
- `install.sh`
- `lib/state.sh`
- `uninstall.sh`
- `verify.sh`

Run the scripts at your own risk and read them first. They were tested on the Mac and versions above; yours may differ.
