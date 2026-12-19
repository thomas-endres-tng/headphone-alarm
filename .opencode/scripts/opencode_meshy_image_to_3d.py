#!/usr/bin/env python3
"""
Convert an image to a 3D model using Meshy's Image-to-3D API.

- Reads API key from:
  ${OPENCODE_CONFIG_DIR:-~/.config/opencode}/secrets/meshy_api_key
  (one-line key file), or falls back to env MESHY_API_KEY.
- Encodes the image as a base64 data URI and submits it to Meshy.
- Polls until the task completes, then downloads the model file.
"""

from __future__ import annotations

import argparse
import base64
import json
import mimetypes
import os
import sys
import time
from pathlib import Path
from urllib.request import Request, urlopen
from urllib.error import HTTPError, URLError

MESHY_BASE_URL = "https://api.meshy.ai/openapi/v1"


def read_api_key() -> str:
    config_dir = os.environ.get("OPENCODE_CONFIG_DIR") or str(
        Path.home() / ".config" / "opencode"
    )
    key_file = Path(config_dir) / "secrets" / "meshy_api_key"

    if key_file.exists():
        key = key_file.read_text(encoding="utf-8").strip()
        if key:
            return key

    key = os.environ.get("MESHY_API_KEY", "").strip()
    if key:
        return key

    raise SystemExit(
        "No Meshy API key found. Put it in "
        f"{key_file} (recommended) or set MESHY_API_KEY."
    )


def image_to_data_uri(image_path: Path) -> str:
    """Read an image file and return a base64 data URI string."""
    mime_type, _ = mimetypes.guess_type(str(image_path))
    if mime_type is None:
        suffix = image_path.suffix.lower()
        mime_map = {
            ".png": "image/png",
            ".jpg": "image/jpeg",
            ".jpeg": "image/jpeg",
        }
        mime_type = mime_map.get(suffix, "image/png")

    raw = image_path.read_bytes()
    b64 = base64.b64encode(raw).decode("ascii")
    return f"data:{mime_type};base64,{b64}"


def api_request(
    method: str, endpoint: str, api_key: str, body: dict | None = None
) -> dict:
    """Make an HTTP request to the Meshy API and return the parsed JSON."""
    url = f"{MESHY_BASE_URL}{endpoint}"
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }

    data = None
    if body is not None:
        data = json.dumps(body).encode("utf-8")

    req = Request(url, data=data, headers=headers, method=method)

    try:
        with urlopen(req) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except HTTPError as e:
        error_body = e.read().decode("utf-8", errors="replace")
        raise SystemExit(f"Meshy API error (HTTP {e.code}): {error_body}")
    except URLError as e:
        raise SystemExit(f"Network error contacting Meshy API: {e.reason}")


def create_task(
    api_key: str,
    data_uri: str,
    model_type: str,
    ai_model: str,
    target_polycount: int,
    enable_pbr: bool,
    should_texture: bool,
    moderation: bool,
    target_formats: list[str],
) -> str:
    """Create an Image-to-3D task and return the task ID."""
    payload = {
        "image_url": data_uri,
        "model_type": model_type,
        "ai_model": ai_model,
        "target_polycount": target_polycount,
        "enable_pbr": enable_pbr,
        "should_texture": should_texture,
        "moderation": moderation,
        "target_formats": target_formats,
    }

    result = api_request("POST", "/image-to-3d", api_key, payload)
    task_id = result.get("result")
    if not task_id:
        raise SystemExit(f"Unexpected response from Meshy: {result}")
    return task_id


def poll_task(api_key: str, task_id: str, poll_interval: int, timeout: int) -> dict:
    """Poll a task until it reaches a terminal state. Return the task object."""
    start = time.time()
    while True:
        elapsed = time.time() - start
        if elapsed > timeout:
            raise SystemExit(
                f"Timed out after {timeout}s waiting for Meshy task {task_id}. "
                "You can check status later via the Meshy dashboard."
            )

        task = api_request("GET", f"/image-to-3d/{task_id}", api_key)
        status = task.get("status", "UNKNOWN")
        progress = task.get("progress", 0)

        print(
            f"  Task {task_id}: status={status} progress={progress}%  "
            f"({int(elapsed)}s elapsed)",
            file=sys.stderr,
        )

        if status == "SUCCEEDED":
            return task
        elif status in ("FAILED", "CANCELED"):
            error_msg = (
                task.get("task_error", {}).get("message", "")
                or "No error details provided."
            )
            raise SystemExit(f"Meshy task {status}: {error_msg}")

        time.sleep(poll_interval)


def download_file(url: str, dest: Path) -> None:
    """Download a file from a URL to a local path."""
    req = Request(url)
    try:
        with urlopen(req) as resp:
            dest.write_bytes(resp.read())
    except (HTTPError, URLError) as e:
        raise SystemExit(f"Failed to download model from {url}: {e}")


def optimize_glb_textures(glb_path: Path, max_size: int = 512, jpeg_quality: int = 85) -> None:
    """Reduce textures embedded in a GLB file in-place.

    Resizes textures to *max_size* and converts them to JPEG.
    On failure, logs a warning and keeps the original file intact.
    """
    try:
        # Import the reduction function from the sibling script
        script_dir = Path(__file__).resolve().parent
        if str(script_dir) not in sys.path:
            sys.path.insert(0, str(script_dir))
        from opencode_reduce_glb_textures import reduce_glb_textures
    except ImportError as e:
        print(
            f"Warning: could not import texture reduction module: {e}",
            file=sys.stderr,
        )
        return

    tmp_path = glb_path.with_suffix(".reduced.glb")
    try:
        result = reduce_glb_textures(
            input_path=glb_path,
            output_path=tmp_path,
            max_size=max_size,
            target_format="jpeg",
            jpeg_quality=jpeg_quality,
        )
        if result.get("images"):
            # Replace original with reduced version
            tmp_path.replace(glb_path)
            print(f"GLB textures reduced: {glb_path}", file=sys.stderr)
        else:
            # No embedded textures — skip replacement
            if tmp_path.exists():
                tmp_path.unlink()
            print("GLB has no embedded textures, skipping reduction.", file=sys.stderr)
    except Exception as e:
        print(f"Warning: GLB texture reduction failed: {e}", file=sys.stderr)
        if tmp_path.exists():
            tmp_path.unlink()


def normalize_out_path(out: str, fmt: str) -> Path:
    p = Path(out).expanduser()
    if out.endswith("/") or (p.exists() and p.is_dir()):
        p = p / f"model.{fmt}"
    if p.suffix == "":
        p = p.with_suffix(f".{fmt}")
    return p


def main() -> int:
    parser = argparse.ArgumentParser(
        description="OpenCode helper: convert image to 3D model via Meshy."
    )
    parser.add_argument("--image", required=True, help="Path to the input image file.")
    parser.add_argument("--out", required=True, help="Where to save the 3D model file.")
    parser.add_argument(
        "--format",
        default="glb",
        choices=["glb", "fbx", "obj", "usdz"],
        help="Output 3D format (default: glb).",
    )
    parser.add_argument(
        "--model-type",
        default="smart-topology",
        choices=["smart-topology", "standard"],
        help="Mesh generation type (default: smart-topology).",
    )
    parser.add_argument(
        "--ai-model",
        default="meshy-t2",
        choices=["meshy-t2", "meshy-t1", "meshy-5", "meshy-6", "latest"],
        help=(
            "Meshy AI model (default: meshy-t2). Use meshy-t1/meshy-t2 with "
            "--model-type smart-topology, meshy-5/meshy-6/latest with standard."
        ),
    )
    parser.add_argument(
        "--target-polycount",
        type=int,
        default=4000,
        help=(
            "Target polygon count (default: 4000). Range 100-15000 for "
            "smart-topology, 100-300000 for standard."
        ),
    )
    parser.add_argument(
        "--enable-pbr",
        action="store_true",
        help="Generate PBR maps (metallic, roughness, normal).",
    )
    parser.add_argument(
        "--no-texture",
        action="store_true",
        help="Skip texture generation (mesh only).",
    )
    parser.add_argument(
        "--no-moderation",
        action="store_true",
        help="Disable input content moderation (enabled by default).",
    )
    parser.add_argument(
        "--poll-interval",
        type=int,
        default=10,
        help="Seconds between status polls (default: 10).",
    )
    parser.add_argument(
        "--timeout",
        type=int,
        default=600,
        help="Max seconds to wait for task completion (default: 600).",
    )

    args = parser.parse_args()

    # --- Validate input image ---
    image_path = Path(args.image).expanduser()
    if not image_path.exists():
        raise SystemExit(f"Input image not found: {image_path}")
    if image_path.suffix.lower() not in (".png", ".jpg", ".jpeg"):
        raise SystemExit(
            f"Unsupported image format '{image_path.suffix}'. "
            "Meshy supports .png, .jpg, .jpeg."
        )

    # --- Read API key ---
    api_key = read_api_key()

    # --- Prepare output path ---
    out_path = normalize_out_path(args.out, args.format)
    out_path.parent.mkdir(parents=True, exist_ok=True)

    # --- Encode image as data URI ---
    print(f"Encoding image: {image_path}", file=sys.stderr)
    data_uri = image_to_data_uri(image_path)

    # --- Create Meshy task ---
    should_texture = not args.no_texture
    print("Submitting Image-to-3D task to Meshy...", file=sys.stderr)
    task_id = create_task(
        api_key=api_key,
        data_uri=data_uri,
        model_type=args.model_type,
        ai_model=args.ai_model,
        target_polycount=args.target_polycount,
        enable_pbr=args.enable_pbr,
        should_texture=should_texture,
        moderation=not args.no_moderation,
        target_formats=[args.format],
    )
    print(f"Task created: {task_id}", file=sys.stderr)

    # --- Poll until done ---
    print("Waiting for task to complete...", file=sys.stderr)
    task = poll_task(api_key, task_id, args.poll_interval, args.timeout)

    # --- Download the model ---
    model_urls = task.get("model_urls", {})
    download_url = model_urls.get(args.format)
    if not download_url:
        available = [k for k, v in model_urls.items() if v]
        raise SystemExit(
            f"Format '{args.format}' not available. "
            f"Available formats: {', '.join(available)}"
        )

    print(f"Downloading {args.format} model...", file=sys.stderr)
    download_file(download_url, out_path)

    # --- Reduce GLB textures (only for GLB format) ---
    if args.format == "glb":
        print("Optimizing GLB textures...", file=sys.stderr)
        optimize_glb_textures(out_path)

    # --- Output results (machine-readable on stdout) ---
    print(str(out_path))
    print(f"task_id={task_id}", file=sys.stderr)
    print(f"Model saved to: {out_path}", file=sys.stderr)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
