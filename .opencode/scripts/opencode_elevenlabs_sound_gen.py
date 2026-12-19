#!/usr/bin/env python3
"""
Generate sound effects with ElevenLabs API and save them to disk.

- Reads API key from:
  ${OPENCODE_CONFIG_DIR:-~/.config/opencode}/secrets/elevenlabs_api_key
  (one-line key file), or falls back to env ELEVENLABS_API_KEY.
- Saves audio output to the requested path.
"""

from __future__ import annotations

import argparse
import os
from pathlib import Path
import sys


def read_api_key() -> str:
    config_dir = os.environ.get("OPENCODE_CONFIG_DIR") or str(
        Path.home() / ".config" / "opencode"
    )
    key_file = Path(config_dir) / "secrets" / "elevenlabs_api_key"

    if key_file.exists():
        key = key_file.read_text(encoding="utf-8").strip()
        if key:
            return key

    key = os.environ.get("ELEVENLABS_API_KEY", "").strip()
    if key:
        return key

    raise SystemExit(
        "No API key found. Put it in "
        f"{key_file} (recommended) or set ELEVENLABS_API_KEY."
    )


def normalize_out_path(out: str, fmt: str) -> Path:
    p = Path(out).expanduser()
    # If user provided a directory, create a default filename.
    if out.endswith("/") or (p.exists() and p.is_dir()):
        p = p / f"sound_effect.{fmt}"

    # If no suffix, append format extension
    if p.suffix == "":
        p = p.with_suffix(f".{fmt}")

    return p


def main() -> int:
    parser = argparse.ArgumentParser(
        description="OpenCode helper: generate sound effect and save to a path."
    )
    parser.add_argument(
        "--prompt", required=True, help="Text prompt for the sound effect."
    )
    parser.add_argument("--out", required=True, help="Where to save the audio file.")
    parser.add_argument(
        "--duration",
        type=float,
        default=None,
        help="Duration of sound effect in seconds (0.5-25.0).",
    )
    parser.add_argument(
        "--prompt_influence",
        type=float,
        default=0.3,
        help="How closely to follow the prompt (0.0-1.0).",
    )
    parser.add_argument(
        "--audio_format", default="mp3", choices=["mp3", "wav"], help="Output format."
    )
    parser.add_argument(
        "--model_id",
        default="eleven_text_to_sound_v2",
        help="Model ID to use for sound generation.",
    )

    args = parser.parse_args()

    # Validate parameters
    if args.duration is not None and not 0.5 <= args.duration <= 25.0:
        raise SystemExit("Duration must be between 0.5 and 25.0 seconds.")

    if not 0.0 <= args.prompt_influence <= 1.0:
        raise SystemExit("Prompt influence must be between 0.0 and 1.0.")

    api_key = read_api_key()

    out_path = normalize_out_path(args.out, args.audio_format)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    try:
        # Import ElevenLabs SDK
        from elevenlabs import ElevenLabs
    except Exception as e:
        raise SystemExit(
            "Missing dependency. Install with: uv pip install elevenlabs\n"
            f"Original error: {e}"
        )

    try:
        client = ElevenLabs(api_key=api_key)

        # Generate sound effect using the correct ElevenLabs API
        # According to the API docs, the parameters are:
        # - text (required): The prompt/description
        # - duration_seconds (optional): Duration of the sound (0.5-25.0)
        # - prompt_influence (optional): How closely to follow the prompt (0.0-1.0)
        # - model_id (optional): Model to use for generation

        # Convert audio format to ElevenLabs format
        if args.audio_format.lower() == "mp3":
            output_format = "mp3_44100_128"  # MP3 at 44.1kHz and 128kbps
        else:
            output_format = "pcm_44100"  # WAV equivalent

        sound_effect = client.text_to_sound_effects.convert(
            text=args.prompt,
            duration_seconds=args.duration,
            prompt_influence=args.prompt_influence,
            model_id=args.model_id,
            output_format=output_format,
        )

        # Save the sound effect to file
        with open(out_path, "wb") as f:
            for chunk in sound_effect:
                f.write(chunk)

        # Print only the final path (safe for logs)
        print(str(out_path))
        return 0

    except Exception as e:
        raise SystemExit(f"Failed to generate sound effect: {e}")


if __name__ == "__main__":
    raise SystemExit(main())
