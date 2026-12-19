#!/usr/bin/env python3
"""
Generate an image with OpenAI GPT Image models and save it to disk.

- Reads API key from:
  ${OPENCODE_CONFIG_DIR:-~/.config/opencode}/secrets/openai_api_key
  (one-line key file), or falls back to env OPENAI_API_KEY.
- Saves base64 image output to the requested path.
- Optional --remove-bg flag runs fal.ai background removal as a post-processing step.
"""

from __future__ import annotations

import argparse
import base64
import os
import subprocess
from pathlib import Path
import sys

try:
    from PIL import Image as PILImage
except ImportError:
    PILImage = None  # type: ignore[assignment,misc]


def convert_to_jpeg(image_path: Path, quality: int = 85) -> Path:
    """Convert an image to JPEG using Pillow. Returns the new path (.jpg).

    Skips conversion if the image has an alpha channel (transparency).
    If Pillow is not available, returns the original path unchanged.
    """
    if PILImage is None:
        print("Warning: Pillow not installed, skipping JPEG conversion.", file=sys.stderr)
        return image_path

    img = PILImage.open(image_path)
    if img.mode in ("RGBA", "LA", "PA"):
        print("Image has alpha channel, keeping PNG.", file=sys.stderr)
        return image_path

    if img.mode != "RGB":
        img = img.convert("RGB")

    jpg_path = image_path.with_suffix(".jpg")
    img.save(jpg_path, format="JPEG", quality=quality)

    # Remove original if extension changed
    if jpg_path != image_path and image_path.exists():
        image_path.unlink()

    print(f"Converted to JPEG: {jpg_path}", file=sys.stderr)
    return jpg_path


def read_api_key() -> str:
    config_dir = os.environ.get("OPENCODE_CONFIG_DIR") or str(
        Path.home() / ".config" / "opencode"
    )
    key_file = Path(config_dir) / "secrets" / "openai_api_key"

    if key_file.exists():
        key = key_file.read_text(encoding="utf-8").strip()
        if key:
            return key

    key = os.environ.get("OPENAI_API_KEY", "").strip()
    if key:
        return key

    raise SystemExit(
        f"No API key found. Put it in {key_file} (recommended) or set OPENAI_API_KEY."
    )


def normalize_out_path(out: str, fmt: str) -> Path:
    p = Path(out).expanduser()
    # If user provided a directory, create a default filename.
    if out.endswith("/") or (p.exists() and p.is_dir()):
        p = p / f"image.{fmt}"

    # If no suffix, append format extension
    if p.suffix == "":
        p = p.with_suffix(f".{fmt}")

    return p


def main() -> int:
    parser = argparse.ArgumentParser(
        description="OpenCode helper: generate image and save to a path."
    )
    parser.add_argument("--prompt", required=True, help="Text prompt for the image.")
    parser.add_argument(
        "--out", required=True, help="Where to save the image (file path)."
    )
    parser.add_argument(
        "--model",
        default="gpt-image-1.5",
        help="GPT Image model (default: gpt-image-1.5).",
    )
    parser.add_argument(
        "--size", default="1024x1024", help='Image size, e.g. "1024x1024".'
    )
    parser.add_argument(
        "--quality",
        default=None,
        choices=[None, "low", "medium", "high"],
        help="Optional quality.",
    )
    parser.add_argument(
        "--background",
        default=None,
        choices=[None, "auto", "transparent", "opaque"],
        help="Optional background.",
    )
    parser.add_argument(
        "--format",
        default="jpg",
        choices=["png", "jpg"],
        help="Output format/extension (default: jpg).",
    )
    parser.add_argument(
        "--remove-bg",
        action="store_true",
        help="Remove the background after generation using fal.ai (requires fal API key).",
    )

    args = parser.parse_args()

    api_key = read_api_key()

    out_path = normalize_out_path(args.out, args.format)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    try:
        # Official SDK
        from openai import OpenAI
    except Exception as e:
        raise SystemExit(
            f"Missing dependency. Install with: pip install openai\nOriginal error: {e}"
        )

    client = OpenAI(api_key=api_key)

    # Build request (only include optional params if set)
    req = {
        "model": args.model,
        "prompt": args.prompt,
        "n": 1,
        "size": args.size,
    }
    if args.quality is not None:
        req["quality"] = args.quality
    if args.background is not None:
        req["background"] = args.background
    # Some SDK versions use output_format; keep it conservative:
    # We'll just save using the provided extension and decode returned bytes.

    img = client.images.generate(**req)
    b64 = img.data[0].b64_json
    image_bytes = base64.b64decode(b64)

    # OpenAI returns PNG bytes regardless of requested format.
    # Write to a .png temp file first, then convert as needed.
    raw_path = out_path.with_suffix(".png")
    raw_path.write_bytes(image_bytes)

    # Optional: remove background via fal.ai
    if args.remove_bg:
        script_dir = Path(__file__).resolve().parent
        bg_script = script_dir / "opencode_fal_remove_bg.py"
        if not bg_script.exists():
            print(
                f"Warning: --remove-bg requested but {bg_script} not found. "
                "Skipping background removal.",
                file=sys.stderr,
            )
        else:
            # Run background removal in-place (overwrite the generated image)
            result = subprocess.run(
                [
                    sys.executable,
                    str(bg_script),
                    "--image",
                    str(raw_path),
                    "--out",
                    str(raw_path),
                ],
                capture_output=True,
                text=True,
            )
            if result.returncode != 0:
                print(
                    f"Warning: background removal failed: {result.stderr.strip()}",
                    file=sys.stderr,
                )
            else:
                print(f"Background removed: {result.stdout.strip()}", file=sys.stderr)
        # --remove-bg always produces PNG; use the raw_path as final
        out_path = raw_path
    elif args.format == "png":
        # Already PNG, just ensure the path is correct
        out_path = raw_path
    else:
        # Convert to JPEG (default) — handles jpg and any other format
        out_path = convert_to_jpeg(raw_path)

    # Print only the final path (safe for logs)
    print(str(out_path))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
