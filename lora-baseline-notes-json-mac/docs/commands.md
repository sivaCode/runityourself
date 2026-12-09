# The commands, in order

Score a local LLM before you fine-tune it: 76/100 with mlx-lm on a Mac: every command the video runs, by chapter. `install.sh` does the same with checks; `uninstall.sh` undoes it.

### Install mlx-lm and the model

```sh
./install.sh
source .venv/bin/activate
```

### Twenty test notes

```sh
ls notes
cat notes/note-09.txt
cat prompt.txt
```

### One note, one reply

```sh
cat prompt.txt notes/note-09.txt | mlx_lm.generate --model mlx-community/Qwen3-1.7B-bf16 --max-tokens 1024 --chat-template-config '{"enable_thinking": false}' --prompt -
```

### The baseline

```sh
python baseline.py
```

### The misses up close

```sh
python baseline.py --show note-09
```

### Verify

```sh
./verify.sh
```
