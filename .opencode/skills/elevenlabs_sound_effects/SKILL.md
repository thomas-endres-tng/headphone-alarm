---
name: elevenlabs_sound_effects
description: Generate sound effects and audio clips using ElevenLabs API and save them to user-specified paths. Reads API key from OpenCode secrets directory.
license: MIT
compatibility: opencode
metadata:
  tools: bash, read, write
---

# ElevenLabs Sound Effects Generation

## What this skill does
When the user asks to create a sound effect or audio clip:
1) Ask for:
   - Text prompt (what sound/audio to generate)
   - Output file path (where to save)
   - Optional: duration (seconds), prompt_influence (0.0-1.0), audio_format (mp3/wav), model_id
2) Run the helper script:
   `python3 .opencode/scripts/opencode_elevenlabs_sound_gen.py --prompt "<PROMPT>" --out "<OUTPUT_PATH>" [--duration 5.0] [--prompt_influence 0.3] [--audio_format mp3] [--model_id eleven_text_to_sound_v2]`

## Secrets / API key location
This skill expects the API key in the OpenCode config directory under:

- `${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/elevenlabs_api_key`

The file must contain ONLY the API key (one line).

Fallbacks:
- If the file is missing, the script will use `ELEVENLABS_API_KEY` from the environment.

## Behavior rules
- Never print the API key.
- Always create parent directories for the output path if needed.
- If the user gives a path without an extension, append the chosen format extension (.mp3 or .wav).
- On success, respond with the final saved path.
- Handle errors gracefully and provide informative error messages.

## Quick setup commands
- Create skill dir:
  `mkdir -p .opencode/skills/elevenlabs_sound_effects`
- Create script dir:
  `mkdir -p .opencode/scripts`
- Create secrets dir:
  `mkdir -p ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets`
- Put key in:
  `chmod 700 ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets`
  `chmod 600 ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/elevenlabs_api_key`

## Dependencies
- Python 3.9+
- `pip install elevenlabs`
(Uses ElevenLabs Python SDK for sound effect generation.)

## Supported Audio Formats
- MP3 (default)
- WAV

## Parameters
| Flag | Default | Description |
|------|---------|-------------|
| `--prompt` | (required) | Text description of the sound effect to generate |
| `--out` | (required) | Where to save the audio file |
| `--duration` | `None` | Duration of the sound effect in seconds (0.5-25.0) |
| `--prompt_influence` | `0.3` | How closely to follow the prompt (0.0-1.0) |
| `--audio_format` | `mp3` | Output format: `mp3` or `wav` |
| `--model_id` | `eleven_text_to_sound_v2` | Model ID to use for sound generation |

## Example Usage
```
# Generate a tank sound effect
python3 .opencode/scripts/opencode_elevenlabs_sound_gen.py \
  --prompt "Military tank engine rumbling and moving" \
  --out "./sounds/tank_engine.mp3" \
  --duration 8.0 \
  --prompt_influence 0.7

# Generate a soldier voice clip
python3 .opencode/scripts/opencode_elevenlabs_sound_gen.py \
  --prompt "Soldier yelling 'Yes sir!' in a military tone" \
  --out "./sounds/soldier_yes_sir.wav" \
  --audio_format wav \
  --prompt_influence 0.8
```
