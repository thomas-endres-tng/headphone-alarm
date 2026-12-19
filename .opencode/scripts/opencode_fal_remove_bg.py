#!/usr/bin/env python3
"""
Remove the background from an image using fal.ai's Bria RMBG 2.0 API.

- Reads API key from:
  ${OPENCODE_CONFIG_DIR:-~/.config/opencode}/secrets/fal_api_key
  (one-line key file), or falls back to env FAL_KEY.
- Accepts a local image file or a URL.
- Saves the result as a PNG with transparency.
"""

from __future__ import annotations

import argparse
import base64
import json
import mimetypes
import os
import sys
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

FAL_ENDPOINT = "https://fal.run/fal-ai/bria/background/remove"


def read_api_key() -> str:
    config_dir = os.environ.get("OPENCODE_CONFIG_DIR") or str(
        Path.home() / ".config" / "opencode"
    )
    key_file = Path(config_dir) / "secrets" / "fal_api_key"

    if key_file.exists():
        key = key_file.read_text(encoding="utf-8").strip()
        if key:
            return key

    key = os.environ.get("FAL_KEY", "").strip()
    if key:
        return key

    raise SystemExit(
        f"No fal.ai API key found. Put it in {key_file} (recommended) or set FAL_KEY."
    )


def image_to_data_uri(image_path: Path) -> str:
    """Read a local image file and return a base64 data URI string."""
    mime_type, _ = mimetypes.guess_type(str(image_path))
    if mime_type is None:
        suffix = image_path.suffix.lower()
        mime_map = {
            ".png": "image/png",
            ".jpg": "image/jpeg",
            ".jpeg": "image/jpeg",
            ".webp": "image/webp",
            ".gif": "image/gif",
        }
        mime_type = mime_map.get(suffix, "image/png")

    raw = image_path.read_bytes()
    b64 = base64.b64encode(raw).decode("ascii")
    return f"data:{mime_type};base64,{b64}"


def is_url(s: str) -> bool:
    return s.startswith("http://") or s.startswith("https://")


def remove_background(api_key: str, image_url: str) -> str:
    """Call fal.ai background removal API and return the result image URL."""
    payload = json.dumps({"image_url": image_url}).encode("utf-8")

    req = Request(
        FAL_ENDPOINT,
        data=payload,
        headers={
            "Authorization": f"Key {api_key}",
            "Content-Type": "application/json",
        },
        method="POST",
    )

    try:
        with urlopen(req, timeout=120) as resp:
            body = json.loads(resp.read().decode("utf-8"))
    except HTTPError as e:
        error_body = e.read().decode("utf-8", errors="replace")
        raise SystemExit(f"fal.ai API error (HTTP {e.code}): {error_body}")
    except URLError as e:
        raise SystemExit(f"Network error: {e.reason}")

    image_info = body.get("image", {})
    result_url = image_info.get("url")
    if not result_url:
        raise SystemExit(f"Unexpected API response (no image URL): {body}")

    return result_url


def download_file(url: str, dest: Path) -> None:
    """Download a file from a URL and save it to disk."""
    req = Request(url, method="GET")
    try:
        with urlopen(req, timeout=120) as resp:
            dest.write_bytes(resp.read())
    except (HTTPError, URLError) as e:
        raise SystemExit(f"Failed to download result: {e}")


def normalize_out_path(out: str) -> Path:
    p = Path(out).expanduser()
    if out.endswith("/") or (p.exists() and p.is_dir()):
        p = p / "image_no_bg.png"
    if p.suffix == "":
        p = p.with_suffix(".png")
    return p


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Remove background from an image using fal.ai Bria RMBG 2.0."
    )
    parser.add_argument(
        "--image",
        required=True,
        help="Path to a local image file, or an HTTPS URL.",
    )
    parser.add_argument(
        "--out",
        required=True,
        help="Where to save the resulting PNG (with transparency).",
    )

    args = parser.parse_args()
    api_key = read_api_key()

    # Resolve input: local file -> data URI, or use URL directly
    if is_url(args.image):
        image_url = args.image
    else:
        image_path = Path(args.image).expanduser()
        if not image_path.exists():
            raise SystemExit(f"Input image not found: {image_path}")
        image_url = image_to_data_uri(image_path)

    out_path = normalize_out_path(args.out)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    result_url = remove_background(api_key, image_url)
    download_file(result_url, out_path)

    print(str(out_path))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
