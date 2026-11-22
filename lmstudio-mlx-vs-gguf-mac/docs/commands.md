# The commands, in order

Faster local AI on your 16 GB Mac with LM Studio: one format won: every command the video runs, by chapter. `install.sh` does the same with checks; `uninstall.sh` undoes it.

### Where part 1 ended

```sh
lms daemon status
lms runtime ls
lms ls
```

### Download the MLX build

```sh
lms get https://huggingface.co/mlx-community/granite-4.1-3b-4bit -y
lms ls
```

### Memory forecast

```sh
lms load ibm/granite-4.1-3b -c 4096 --estimate-only
lms load mlx-community/granite-4.1-3b -c 4096 --estimate-only
```

### Run the GGUF build

```sh
lms unload --all
lms load ibm/granite-4.1-3b -c 4096 --parallel 1 --identifier granite-gguf -y
lms ps
lms chat granite-gguf --dont-fetch-catalog --stats -p "In exactly 8 numbered sentences, explain how the gears on a bicycle work."
```

### Run the MLX build

```sh
lms unload --all
lms load mlx-community/granite-4.1-3b -c 4096 --parallel 1 --identifier granite-mlx -y
lms ps
lms chat granite-mlx --dont-fetch-catalog --stats -p "In exactly 8 numbered sentences, explain how the gears on a bicycle work."
```

### The benchmark

```sh
./bench.sh
```

### Keep the faster one

```sh
lms unload --all
rm -r ~/.lmstudio/models/mlx-community
lms ls
```

### Verify

```sh
./verify.sh
```
