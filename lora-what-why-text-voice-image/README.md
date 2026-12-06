> **Run It Yourself:** 85.1 MB file teaches local AI an icon style: LoRA on a Mac
>
> [The commands, in order](docs/commands.md) · [What it builds](docs/architecture.html) · [References](docs/references.md)

# LoRA on your Mac, part 1: what a LoRA is, in text, voice and images (Run It Yourself)

Companion files for the Run It Yourself video (its link is added here once it is published).

**What it is.** Part 1 of the course "LoRA fine-tuning on your Mac, in order". It explains LoRA (Low-Rank Adaptation,
Hu et al., arXiv 2106.09685): the base model stays frozen and two thin matrices are trained beside its layers, so the
new behaviour lives in a small adapter file next to a big model. Three real, licence-clear adapters show it in text,
speech recognition and images. **Nothing is installed in this part** and no model is downloaded. The scripts here
only re-read the public pages the video quotes and check every number and licence on screen.

| Area | Adapter | Adapter file | Base model | Base weights | Adapter / base |
|---|---|---|---|---|---|
| Text (addresses → JSON) | gagan1985/qwen3-0.6b-indian-address-parser (Apache-2.0) | 23.1 MB | Qwen/Qwen3-0.6B (Apache-2.0) | 1.50 GB | 1.54% |
| Voice (speech recognition, air-traffic-control jargon) | thomaseibner/whisper-large-v3-turbo-us-atc-v3 (MIT) | 55.8 MB | openai/whisper-large-v3-turbo (MIT) | 1.62 GB | 3.45% |
| Image (an app-icon style) | artificialguybr/ICONS-REDMOND-ZIMAGETURBO (Apache-2.0) | 85.1 MB | Tongyi-MAI/Z-Image-Turbo (Apache-2.0), transformer files | 24.62 GB | 0.35% |

Sizes are decimal (1 MB = 1,000,000 bytes), read from the Hugging Face model API on 5 Dec 2026 and checked again on
build day.

- **Requirements:** a Mac (or any machine with bash), an internet connection, and the tools macOS already has:
  `curl`, `jq`, `perl`. No Python, no account, no sign-in, no API key.
- **Steps:**
  1. `./install.sh` reads today's copies of 21 public pages (Hugging Face model API and pages, arXiv, GitHub, and
     the Agent Skills docs at platform.claude.com and agentskills.io) into `.check/` next to the scripts. About 4 s
     and 1.4 MB.
  2. `./sizes.sh` prints each adapter next to its base model, with both licences and the size ratio.
  3. `./verify.sh` checks every fact the video quotes: licences, "not gated", file sizes, the adapter counts on the
     base pages, the paper's abstract numbers, mlx-lm's licence and release, the lines the video takes from the
     Agent Skills pages (what a skill is and how it loads into context), and that the episode's dated captures
     are present and unchanged. It prints `ALL CHECKS PASSED` or the failing checks. Outside the episode folder, set
     `RIY_EPISODE_DIR` to the folder that holds `sources.csv`.
  4. `./uninstall.sh` removes `.check/`. That's all there is to remove.
- **Licences:** the course's tool, **mlx-lm, is MIT** (Copyright © 2023 Apple Inc.): a business may use, change and
  ship it, keeping the notice. Not installed in this part; its full licence card is in the course's last part. The
  paper's reference code, microsoft/LoRA, is MIT. Each adapter above and its base: Apache-2.0 or MIT, both halves
  shown, read 5 Dec 2026. The paper itself is on arXiv under arXiv's non-exclusive distribution licence: read it
  there. Not legal advice.
- **Backups and updates:** nothing here holds data worth backing up: `.check/` is re-read on every run. Pages change:
  if a repo gets a new commit, `verify.sh` says so and re-checks its licence and sizes; an adapter count only goes up;
  a newer mlx-lm release is reported as a note. The course's training parts cover backing up adapters and checkpoints.

Tested on: Mac mini (M4, 16 GB), macOS, system curl 8.7.1, jq and perl; mlx-lm v0.32.2 (16 Oct 2026) read, not
installed; two clean runs from an empty folder on 5 Dec 2026, and again on 6 Dec 2026 with the Agent Skills pages.

## Files
- `install.sh`
- `uninstall.sh`
- `verify.sh`

Run the scripts at your own risk and read them first. They were tested on the Mac and versions above; yours may differ.
