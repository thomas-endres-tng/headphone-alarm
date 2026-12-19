---
name: image_gen_save
description: Generate an image with OpenAI (GPT Image) and save it to a user-specified path. Reads API key from OpenCode secrets directory.
license: MIT
compatibility: opencode
metadata:
  tools: bash, read, write
---

# Image Generation + Save (OpenAI)

## What this skill does
When the user asks to create an image:
1) Ask for:
   - Prompt (what to generate)
   - Output file path (where to save)
   - Optional: size (e.g. 1024x1024), quality (high/medium/low), background (auto/transparent/opaque), output format (jpg/png/webp)
2) Run the helper script:
   `python3 .opencode/scripts/opencode_image_gen.py --prompt "<PROMPT>" --out "<OUTPUT_PATH>" [--size 1024x1024] [--quality high] [--background auto] [--format jpg] [--model gpt-image-1.5] [--remove-bg]`

**Note:** The default output format is JPEG (`.jpg`) for smaller file sizes. Use `--format png` only when you need transparency (e.g. with `--remove-bg`). When `--remove-bg` is active, output is always PNG regardless of `--format`.

Use `--remove-bg` when generating sprites, characters, items, or objects that will be composited onto a game scene. This flag runs fal.ai Bria RMBG 2.0 as a post-processing step to produce a PNG with transparent background. It requires a fal.ai API key (see below). For best results when using `--remove-bg`, add "on a plain solid-color background" to the prompt.

## Secrets / API key location
This skill expects the API key in the OpenCode config directory under:

- `${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/openai_api_key`

The file must contain ONLY the API key (one line).

Fallbacks:
- If the file is missing, the script will use `OPENAI_API_KEY` from the environment.

When using `--remove-bg`, also provide the fal.ai API key:
- `${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/fal_api_key`
- Fallback: `FAL_KEY` environment variable.

## Behavior rules
- Never print the API key.
- Always create parent directories for the output path if needed.
- If the user gives a path without an extension, append the chosen format extension.
- On success, respond with the final saved path.

## Quick setup commands
- Create skill dir:
  `mkdir -p .opencode/skills/image_gen_save`
- Create script dir:
  `mkdir -p .opencode/scripts`
- Create secrets dir:
  `mkdir -p ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets`
- Put key in:
  `chmod 700 ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets`
  `chmod 600 ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/openai_api_key`

## Dependencies
- Python 3.9+
- `pip install openai`
(Uses OpenAI Images API via the official SDK.)

