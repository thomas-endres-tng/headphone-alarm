---
name: fal_remove_bg
description: Remove the background from an image using fal.ai Bria RMBG 2.0, producing a PNG with transparency. Use for sprites, characters, items, and textures that need transparent backgrounds.
license: MIT
compatibility: opencode
metadata:
  tools: bash, read, write
---

# Background Removal (fal.ai Bria RMBG 2.0)

## What this skill does
Remove the background from an image, producing a PNG with full alpha transparency. Use this whenever you need:
- Game sprites (characters, items, projectiles, UI elements)
- Textures that should be partly transparent
- Objects that will be composited onto a scene
- Any asset that was generated with a background but needs transparency

## How to use
Run the helper script:
```
python3 .opencode/scripts/opencode_fal_remove_bg.py \
  --image "<INPUT_PATH_OR_URL>" \
  --out "<OUTPUT_PATH>"
```

The `--image` argument accepts either:
- A local file path (e.g. `./public/player_raw.png`)
- An HTTPS URL (e.g. `https://example.com/image.png`)

The output is always a PNG with transparency.

## Parameters
| Flag | Required | Description |
|------|----------|-------------|
| `--image` | Yes | Path to a local image file, or an HTTPS URL |
| `--out` | Yes | Where to save the resulting PNG (with transparency) |

## Secrets / API key location
This skill expects the fal.ai API key in the OpenCode config directory under:

- `${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/fal_api_key`

The file must contain ONLY the API key (one line).

Fallbacks:
- If the file is missing, the script will use `FAL_KEY` from the environment.

## Behavior rules
- Never print the API key.
- Always create parent directories for the output path if needed.
- If the user gives a path without an extension, append `.png`.
- On success, respond with the final saved path.
- The output is always PNG format with alpha transparency.

## Quick setup commands
- Create secrets dir:
  `mkdir -p ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets`
- Put key in:
  `echo -n "YOUR_FAL_KEY" > ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/fal_api_key`
  `chmod 600 ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/fal_api_key`

## Dependencies
- Python 3.9+
- No external packages required (uses urllib from the standard library)

## Example Usage
```
# Remove background from a local image
python3 .opencode/scripts/opencode_fal_remove_bg.py \
  --image "./public/player_raw.png" \
  --out "./public/player.png"

# Remove background from a URL
python3 .opencode/scripts/opencode_fal_remove_bg.py \
  --image "https://example.com/character.jpg" \
  --out "./public/character.png"
```

## Typical workflow with image generation
1. Generate an image with `image_gen_save` skill using `--remove-bg` flag (which calls this script automatically)
2. Or generate an image first, then run this script separately to remove the background

Both approaches produce the same result: a PNG with transparent background.
