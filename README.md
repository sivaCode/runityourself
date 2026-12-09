# Run It Yourself: the commands

The scripts and commands from the **Run It Yourself** videos: self-hosting and local AI on a Mac, installed for real
on camera and checked with a verify script. One folder per video:

| Folder | Video |
|---|---|
| [colima-docker-mac-basics](colima-docker-mac-basics/) | [Replace Docker Desktop with Colima on your Mac: $0 vs $24/mo](https://youtu.be/Y1gBhMzgs_s) |
| [lmstudio-install-chat-mac](lmstudio-install-chat-mac/) | Local AI on your Mac with LM Studio: a 2.10 GB model, Wi-Fi off |
| [lmstudio-json-output-mac](lmstudio-json-output-mac/) | Prompt or schema for local AI JSON on a Mac: LM Studio's schema, 12/12 |
| [lmstudio-licence-cost-mac](lmstudio-licence-cost-mac/) | Free at work, closed code: local AI on a Mac with LM Studio |
| [lmstudio-local-api-mac](lmstudio-local-api-mac/) | 1.56 s for a local AI answer from Python: LM Studio on a Mac mini |
| [lmstudio-mlx-vs-gguf-mac](lmstudio-mlx-vs-gguf-mac/) | Faster local AI on your 16 GB Mac with LM Studio: one format won |
| [local-ai-memory-measured-mac](local-ai-memory-measured-mac/) | Local AI on your 16 GB Mac with Ollama: 5.3 GB for an 8B model |
| [lora-baseline-notes-json-mac](lora-baseline-notes-json-mac/) | Score a local LLM before you fine-tune it: 76/100 with mlx-lm on a Mac |
| [lora-what-why-text-voice-image](lora-what-why-text-voice-image/) | 85.1 MB file teaches local AI an icon style: LoRA on a Mac |
| [open-webui-ollama-mac](open-webui-ollama-mac/) | Replace ChatGPT Plus with Open WebUI and Ollama on your Mac |
| [paperless-ngx-mac](paperless-ngx-mac/) | Replace Evernote for scanned paperwork with Paperless-ngx on your Mac |
| [private-ai-chat-ollama-mac](private-ai-chat-ollama-mac/) | Run a private AI chatbot on your Mac with Ollama: real speed numbers |
| [stirling-pdf-mac](stirling-pdf-mac/) | Replace Acrobat for OCR and redaction with Stirling-PDF on your Mac |

Each folder has:
- `README.md`: what it sets up, what you need, the steps, licences, backups and updates;
- `install.sh`, `verify.sh`, `uninstall.sh` (and any helper or config): the same steps as the video, with checks.
  `verify.sh` ends with `ALL CHECKS PASSED`; `uninstall.sh` puts your Mac back the way `install.sh` found it;
- `docs/commands.md`: every command the video runs, in order;
- `docs/architecture.html`: what it builds, as a diagram (open it in a browser);
- `docs/references.md`: the sources behind every number and claim, with the date each was read.

Read a script before you run it. They were tested on the Mac and versions their README names; yours may differ.
The scripts are MIT licensed (LICENSE). The software they install keeps its own licence (each README lists it).
