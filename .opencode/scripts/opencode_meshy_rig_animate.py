#!/usr/bin/env python3
"""
Auto-rig a humanoid 3D model and apply animation clips using the Meshy API.

Pipeline:
  1. Create a rigging task (from a local .glb, a public URL, or a previous
     Meshy image-to-3d task id) and wait for the skeleton.
  2. Download the rigged character.
  3. Create one animation task per requested clip, wait for all of them, and
     download each animated model.
  4. Optionally merge every clip into ONE .glb that holds a single copy of the
     mesh plus all clips - the shape a browser game wants.
  5. Optionally shrink embedded GLB textures.
  6. Write a manifest .json describing everything that was produced.

- Reads the API key from:
  ${OPENCODE_CONFIG_DIR:-~/.config/opencode}/secrets/meshy_api_key
  (one-line key file), or falls back to env MESHY_API_KEY.
- Rigging only works on *textured humanoid (bipedal)* meshes.
"""

from __future__ import annotations

import argparse
import base64
import json
import os
import sys
import time
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

MESHY_BASE_URL = "https://api.meshy.ai/openapi/v1"

SCRIPT_DIR = Path(__file__).resolve().parent
ANIMATION_LIBRARY_PATH = SCRIPT_DIR / "meshy_animation_library.json"

# Meshy refuses to rig meshes above this face count.
MAX_RIG_FACES = 300_000
# Data URI payloads much larger than this tend to be rejected or time out.
DATA_URI_WARN_BYTES = 30 * 1024 * 1024


# --------------------------------------------------------------------------- #
# Credentials and HTTP
# --------------------------------------------------------------------------- #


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


def api_request(
    method: str, endpoint: str, api_key: str, body: dict | None = None
) -> dict:
    """Make an HTTP request to the Meshy API and return the parsed JSON."""
    url = f"{MESHY_BASE_URL}{endpoint}"
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = Request(url, data=data, headers=headers, method=method)

    try:
        with urlopen(req) as resp:
            raw = resp.read().decode("utf-8")
            return json.loads(raw) if raw else {}
    except HTTPError as e:
        error_body = e.read().decode("utf-8", errors="replace")
        raise SystemExit(f"Meshy API error (HTTP {e.code}): {error_body}")
    except URLError as e:
        raise SystemExit(f"Network error contacting Meshy API: {e.reason}")


def download_file(url: str, dest: Path) -> None:
    """Download a file from a URL to a local path."""
    try:
        with urlopen(Request(url)) as resp:
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(resp.read())
    except (HTTPError, URLError) as e:
        raise SystemExit(f"Failed to download {dest.name} from Meshy: {e}")


def file_to_data_uri(path: Path, mime_type: str) -> str:
    raw = path.read_bytes()
    if len(raw) > DATA_URI_WARN_BYTES:
        print(
            f"Warning: {path.name} is {len(raw) / 1024 / 1024:.1f} MB. Large data "
            "URIs may be rejected; consider passing a public --model-url instead.",
            file=sys.stderr,
        )
    return f"data:{mime_type};base64,{base64.b64encode(raw).decode('ascii')}"


# --------------------------------------------------------------------------- #
# Animation library
# --------------------------------------------------------------------------- #


def load_animation_library() -> list[dict]:
    if not ANIMATION_LIBRARY_PATH.exists():
        raise SystemExit(
            f"Animation library not found at {ANIMATION_LIBRARY_PATH}. "
            "It ships next to this script."
        )
    data = json.loads(ANIMATION_LIBRARY_PATH.read_text(encoding="utf-8"))
    return data.get("animations", [])


def resolve_action(token: str, library: list[dict]) -> dict:
    """Resolve 'Idle', 'idle' or '0' to a library entry."""
    token = token.strip()
    if not token:
        raise SystemExit("Empty animation name in --animations.")

    if token.isdigit():
        action_id = int(token)
        for entry in library:
            if entry["id"] == action_id:
                return entry
        raise SystemExit(
            f"Unknown action_id {action_id}. Run with --list-animations to browse."
        )

    lowered = token.lower()
    for entry in library:
        if entry["name"].lower() == lowered:
            return entry

    near = [e["name"] for e in library if lowered in e["name"].lower()][:8]
    hint = f" Did you mean: {', '.join(near)}?" if near else ""
    raise SystemExit(
        f"Unknown animation '{token}'. Run with --list-animations to browse.{hint}"
    )


def print_animation_library(
    library: list[dict], category: str | None, subcategory: str | None, search: str | None
) -> None:
    rows = library
    if category:
        rows = [e for e in rows if e["category"].lower() == category.lower()]
    if subcategory:
        rows = [e for e in rows if e["subcategory"].lower() == subcategory.lower()]
    if search:
        needle = search.lower()
        rows = [
            e
            for e in rows
            if needle in e["name"].lower()
            or needle in e["category"].lower()
            or needle in e["subcategory"].lower()
        ]

    if not rows:
        print("No animations matched the filters.")
        return

    width = max(len(e["name"]) for e in rows)
    for entry in rows:
        print(
            f"{entry['id']:>4}  {entry['name']:<{width}}  "
            f"{entry['category']}/{entry['subcategory']}"
        )
    print(f"\n{len(rows)} animation(s).")


# --------------------------------------------------------------------------- #
# Mesh inspection
# --------------------------------------------------------------------------- #


def import_merge_module():
    """Import the sibling GLB merger, or return None if it is unavailable.

    Imported as a module object on purpose: binding names such as MergeError
    with `from ... import` inside a try block leaves them unbound when the
    import fails, which would blow up the except clause that referenced them.
    """
    if str(SCRIPT_DIR) not in sys.path:
        sys.path.insert(0, str(SCRIPT_DIR))
    try:
        import opencode_merge_glb_animations

        return opencode_merge_glb_animations
    except ImportError as e:
        print(f"Warning: could not import the GLB merger: {e}", file=sys.stderr)
        return None


def estimate_glb_faces(path: Path) -> int | None:
    """Best-effort triangle count for a GLB, or None if it cannot be read."""
    merger = import_merge_module()
    if merger is None:
        return None

    try:
        gltf, _ = merger.read_glb(path)
    except Exception:
        return None

    total = 0
    for mesh in gltf.get("meshes", []):
        for primitive in mesh.get("primitives", []):
            mode = primitive.get("mode", 4)
            if mode != 4:  # only TRIANGLES contribute faces
                continue
            index_accessor = primitive.get("indices")
            if index_accessor is not None:
                count = gltf["accessors"][index_accessor].get("count", 0)
            else:
                position = primitive.get("attributes", {}).get("POSITION")
                if position is None:
                    continue
                count = gltf["accessors"][position].get("count", 0)
            total += count // 3
    return total


# --------------------------------------------------------------------------- #
# Task polling
# --------------------------------------------------------------------------- #


def poll_task(
    api_key: str,
    endpoint: str,
    task_id: str,
    poll_interval: int,
    timeout: int,
    label: str,
) -> dict:
    """Poll a task until it reaches a terminal state. Return the task object."""
    start = time.time()
    while True:
        elapsed = time.time() - start
        if elapsed > timeout:
            raise SystemExit(
                f"Timed out after {timeout}s waiting for {label} task {task_id}. "
                f"The task may still finish - re-check it with "
                f"GET {MESHY_BASE_URL}{endpoint}/{task_id}."
            )

        task = api_request("GET", f"{endpoint}/{task_id}", api_key)
        status = task.get("status", "UNKNOWN")
        progress = task.get("progress", 0)

        print(
            f"  {label} {task_id}: status={status} progress={progress}%  "
            f"({int(elapsed)}s elapsed)",
            file=sys.stderr,
        )

        if status == "SUCCEEDED":
            return task
        if status in ("FAILED", "CANCELED"):
            message = (
                (task.get("task_error") or {}).get("message")
                or "No error details provided."
            )
            raise SystemExit(f"Meshy {label} task {status}: {message}")

        time.sleep(poll_interval)


# --------------------------------------------------------------------------- #
# Rigging and animation
# --------------------------------------------------------------------------- #


def create_rig_task(
    api_key: str,
    model_reference: str,
    reference_kind: str,
    height_meters: float,
    texture_image: str | None,
) -> str:
    payload: dict[str, object] = {"height_meters": height_meters}
    if reference_kind == "task":
        payload["input_task_id"] = model_reference
    else:
        payload["model_url"] = model_reference
    if texture_image:
        payload["texture_image_url"] = texture_image

    result = api_request("POST", "/rigging", api_key, payload)
    task_id = result.get("result")
    if not task_id:
        raise SystemExit(f"Unexpected response from Meshy rigging: {result}")
    return task_id


def create_animation_task(
    api_key: str, rig_task_id: str, action_id: int, fps: int | None
) -> str:
    payload: dict[str, object] = {"rig_task_id": rig_task_id, "action_id": action_id}
    if fps is not None:
        payload["post_process"] = {"operation_type": "change_fps", "fps": fps}

    result = api_request("POST", "/animations", api_key, payload)
    task_id = result.get("result")
    if not task_id:
        raise SystemExit(f"Unexpected response from Meshy animations: {result}")
    return task_id


def optimize_glb_textures(glb_path: Path, max_size: int, jpeg_quality: int = 85) -> bool:
    """Shrink textures embedded in a GLB in place. Returns True when changed.

    Only image bufferViews are rewritten, so skinning and animation data are
    left untouched. On any failure the original file is kept as-is.
    """
    if str(SCRIPT_DIR) not in sys.path:
        sys.path.insert(0, str(SCRIPT_DIR))
    try:
        from opencode_reduce_glb_textures import reduce_glb_textures
    except ImportError as e:
        print(
            f"Warning: skipping texture optimization ({e}). "
            "Install pygltflib and Pillow to enable it.",
            file=sys.stderr,
        )
        return False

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
            tmp_path.replace(glb_path)
            return True
        if tmp_path.exists():
            tmp_path.unlink()
        return False
    except Exception as e:
        print(f"Warning: GLB texture reduction failed for {glb_path.name}: {e}", file=sys.stderr)
        if tmp_path.exists():
            tmp_path.unlink()
        return False


# --------------------------------------------------------------------------- #
# CLI
# --------------------------------------------------------------------------- #


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description=(
            "OpenCode helper: auto-rig a humanoid model and apply Meshy "
            "animation clips."
        )
    )

    source = parser.add_argument_group("input model (choose exactly one)")
    source.add_argument("--model", help="Path to a local textured humanoid .glb file.")
    source.add_argument("--model-url", help="Publicly reachable URL of a .glb model.")
    source.add_argument(
        "--input-task-id",
        help="Id of a previous Meshy task (e.g. image-to-3d) to rig.",
    )
    source.add_argument(
        "--rig-task-id",
        help="Reuse an existing successful rigging task and only add animations.",
    )

    parser.add_argument("--out-dir", help="Directory to write the results into.")
    parser.add_argument(
        "--name",
        help="Base name for the output files (default: input file stem or 'character').",
    )
    parser.add_argument(
        "--animations",
        default="",
        help=(
            "Comma-separated animation names or action ids, e.g. "
            "'Idle,Casual_Walk,92'. Omit to only rig the character."
        ),
    )
    parser.add_argument(
        "--height-meters",
        type=float,
        default=1.7,
        help="Approximate character height in meters (default: 1.7).",
    )
    parser.add_argument(
        "--texture-image",
        help="Optional UV-unwrapped base color .png to help rigging.",
    )
    parser.add_argument(
        "--format",
        default="glb",
        choices=["glb", "fbx"],
        help="Download format for the rigged and animated models (default: glb).",
    )
    parser.add_argument(
        "--fps",
        type=int,
        choices=[24, 25, 30, 60],
        help=(
            "Re-time the animations to this frame rate. Meshy only returns the "
            "re-timed result as FBX, so this is ignored for --format glb."
        ),
    )
    parser.add_argument(
        "--basic-animations",
        action="store_true",
        help="Also download the free walking/running clips included with the rig.",
    )
    parser.add_argument(
        "--merge",
        action="store_true",
        help=(
            "Merge all downloaded clips into a single .glb with one copy of the "
            "mesh (recommended for browser games; GLB only)."
        ),
    )
    parser.add_argument(
        "--keep-clip-files",
        action="store_true",
        help="Keep the per-clip .glb files after merging (default: delete them).",
    )
    parser.add_argument(
        "--no-optimize-textures",
        action="store_true",
        help="Do not shrink embedded GLB textures.",
    )
    parser.add_argument(
        "--max-texture-size",
        type=int,
        default=512,
        help="Maximum texture dimension when optimizing (default: 512).",
    )
    parser.add_argument(
        "--poll-interval", type=int, default=5, help="Seconds between status polls (default: 5)."
    )
    parser.add_argument(
        "--timeout",
        type=int,
        default=900,
        help="Max seconds to wait for each stage (default: 900).",
    )

    listing = parser.add_argument_group("animation library")
    listing.add_argument(
        "--list-animations",
        action="store_true",
        help="Print the available animations and exit (no API key needed).",
    )
    listing.add_argument("--category", help="Filter the listing by category.")
    listing.add_argument("--subcategory", help="Filter the listing by subcategory.")
    listing.add_argument("--search", help="Filter the listing by substring.")

    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()

    library = load_animation_library()

    if args.list_animations:
        print_animation_library(library, args.category, args.subcategory, args.search)
        return 0

    # --- Validate the model source ---
    sources = [
        ("--model", args.model),
        ("--model-url", args.model_url),
        ("--input-task-id", args.input_task_id),
        ("--rig-task-id", args.rig_task_id),
    ]
    provided = [flag for flag, value in sources if value]
    if len(provided) != 1:
        parser.error(
            "Provide exactly one of --model, --model-url, --input-task-id or "
            f"--rig-task-id (got: {', '.join(provided) or 'none'})."
        )

    if not args.out_dir:
        parser.error("--out-dir is required.")

    # --- Resolve requested animations ---
    tokens = [t for t in (args.animations or "").split(",") if t.strip()]
    actions = [resolve_action(t, library) for t in tokens]

    if not actions and not args.basic_animations:
        print(
            "No animations requested; the character will only be rigged. "
            "Pass --animations or --basic-animations to add clips.",
            file=sys.stderr,
        )

    if args.merge and args.format != "glb":
        parser.error("--merge only works with --format glb.")

    fps = args.fps
    if fps and args.format == "glb":
        print(
            "Warning: Meshy only returns the re-timed result as FBX, so --fps is "
            "ignored for --format glb; the clips keep Meshy's native frame rate.",
            file=sys.stderr,
        )
        fps = None

    out_dir = Path(args.out_dir).expanduser()
    out_dir.mkdir(parents=True, exist_ok=True)

    name = args.name
    if not name:
        name = Path(args.model).stem if args.model else "character"

    fmt = args.format
    api_key = read_api_key()

    # --- Stage 1: rigging ---
    rig_task_id = args.rig_task_id
    if rig_task_id:
        print(f"Reusing rigging task {rig_task_id}...", file=sys.stderr)
        rig_task = api_request("GET", f"/rigging/{rig_task_id}", api_key)
        if rig_task.get("status") != "SUCCEEDED":
            raise SystemExit(
                f"Rigging task {rig_task_id} is {rig_task.get('status')}, not SUCCEEDED."
            )
    else:
        if args.model:
            model_path = Path(args.model).expanduser()
            if not model_path.exists():
                raise SystemExit(f"Input model not found: {model_path}")
            if model_path.suffix.lower() != ".glb":
                raise SystemExit(
                    f"Unsupported model format '{model_path.suffix}'. "
                    "Meshy rigging accepts .glb only."
                )
            faces = estimate_glb_faces(model_path)
            if faces is not None:
                print(f"Input mesh: ~{faces:,} triangles.", file=sys.stderr)
                if faces > MAX_RIG_FACES:
                    raise SystemExit(
                        f"The model has ~{faces:,} faces, above Meshy's "
                        f"{MAX_RIG_FACES:,} limit for rigging. Reduce it first "
                        "(Meshy Remesh API, or .opencode/scripts/decimate_glbs.py)."
                    )
            print(f"Encoding model: {model_path}", file=sys.stderr)
            model_reference = file_to_data_uri(model_path, "model/gltf-binary")
            reference_kind = "url"
        elif args.model_url:
            model_reference = args.model_url
            reference_kind = "url"
        else:
            model_reference = args.input_task_id
            reference_kind = "task"

        texture_image = None
        if args.texture_image:
            texture_path = Path(args.texture_image).expanduser()
            if not texture_path.exists():
                raise SystemExit(f"Texture image not found: {texture_path}")
            texture_image = file_to_data_uri(texture_path, "image/png")

        print("Submitting rigging task to Meshy...", file=sys.stderr)
        rig_task_id = create_rig_task(
            api_key=api_key,
            model_reference=model_reference,
            reference_kind=reference_kind,
            height_meters=args.height_meters,
            texture_image=texture_image,
        )
        print(f"Rigging task created: {rig_task_id}", file=sys.stderr)
        rig_task = poll_task(
            api_key, "/rigging", rig_task_id, args.poll_interval, args.timeout, "rig"
        )

    rig_result = rig_task.get("result") or {}
    rigged_url = rig_result.get(f"rigged_character_{fmt}_url")
    if not rigged_url:
        raise SystemExit(
            f"Rigging task {rig_task_id} returned no {fmt.upper()} character. "
            f"Available: {', '.join(k for k, v in rig_result.items() if v)}"
        )

    rigged_path = out_dir / f"{name}_rigged.{fmt}"
    print(f"Downloading rigged character -> {rigged_path.name}", file=sys.stderr)
    download_file(rigged_url, rigged_path)

    manifest: dict[str, object] = {
        "character": name,
        "format": fmt,
        "rig_task_id": rig_task_id,
        "rigged_character": rigged_path.name,
        "clips": [],
    }

    # --- Stage 2: basic animations bundled with the rig ---
    clip_records: list[dict[str, object]] = []
    basic = rig_result.get("basic_animations") or {}
    if args.basic_animations:
        for clip in ("walking", "running"):
            url = basic.get(f"{clip}_{fmt}_url")
            if not url:
                print(f"  Rig has no basic '{clip}' clip in {fmt}; skipped.", file=sys.stderr)
                continue
            clip_path = out_dir / f"{name}_{clip.capitalize()}.{fmt}"
            print(f"Downloading basic {clip} clip -> {clip_path.name}", file=sys.stderr)
            download_file(url, clip_path)
            clip_records.append(
                {
                    "name": clip.capitalize(),
                    "action_id": None,
                    "task_id": rig_task_id,
                    "source": "rig_basic_animations",
                    "file": clip_path.name,
                    "path": clip_path,
                }
            )

    # --- Stage 3: animation tasks ---
    if actions:
        print(
            f"Submitting {len(actions)} animation task(s) for rig {rig_task_id}...",
            file=sys.stderr,
        )
        pending: list[tuple[dict, str]] = []
        for index, action in enumerate(actions):
            task_id = create_animation_task(api_key, rig_task_id, action["id"], fps)
            print(
                f"  {action['name']} (action_id={action['id']}) -> task {task_id}",
                file=sys.stderr,
            )
            pending.append((action, task_id))
            if index < len(actions) - 1:
                time.sleep(0.5)  # stay well inside the rate limit

        for action, task_id in pending:
            task = poll_task(
                api_key,
                "/animations",
                task_id,
                args.poll_interval,
                args.timeout,
                f"animate:{action['name']}",
            )
            result = task.get("result") or {}
            url = result.get(f"animation_{fmt}_url")
            if fps and fmt == "fbx" and result.get("processed_animation_fps_fbx_url"):
                url = result["processed_animation_fps_fbx_url"]
            if not url:
                raise SystemExit(
                    f"Animation task {task_id} returned no {fmt.upper()} file. "
                    f"Available: {', '.join(k for k, v in result.items() if v)}"
                )

            clip_path = out_dir / f"{name}_{action['name']}.{fmt}"
            print(f"Downloading {action['name']} -> {clip_path.name}", file=sys.stderr)
            download_file(url, clip_path)
            clip_records.append(
                {
                    "name": action["name"],
                    "action_id": action["id"],
                    "task_id": task_id,
                    "source": "animation_api",
                    "file": clip_path.name,
                    "path": clip_path,
                }
            )

    # --- Stage 4: merge clips into a single GLB ---
    merged_path: Path | None = None
    if args.merge and fmt == "glb":
        if not clip_records:
            print("Nothing to merge: no animation clips were produced.", file=sys.stderr)
        else:
            merger = import_merge_module()
            if merger is None:
                print(
                    "Warning: the GLB merger is unavailable; keeping the per-clip files.",
                    file=sys.stderr,
                )
            else:
                candidate = out_dir / f"{name}.glb"
                if args.model and candidate.resolve() == Path(args.model).expanduser().resolve():
                    # Never clobber the source model when writing next to it.
                    candidate = out_dir / f"{name}_animated.glb"
                print(f"Merging {len(clip_records)} clip(s) -> {candidate.name}", file=sys.stderr)
                try:
                    merger.merge_glb_animations(
                        candidate,
                        [record["path"] for record in clip_records],
                        [str(record["name"]) for record in clip_records],
                    )
                    merged_path = candidate
                except merger.MergeError as e:
                    print(
                        f"Warning: merge failed ({e}). Keeping the per-clip files.",
                        file=sys.stderr,
                    )
                    merged_path = None

    # --- Stage 5: texture optimization ---
    if fmt == "glb" and not args.no_optimize_textures:
        targets = [merged_path] if merged_path else [record["path"] for record in clip_records]
        targets = [rigged_path, *[t for t in targets if t]]
        print("Optimizing GLB textures...", file=sys.stderr)
        for target in targets:
            optimize_glb_textures(target, args.max_texture_size)

    # --- Stage 6: drop per-clip files that the merge made redundant ---
    if merged_path and not args.keep_clip_files:
        for record in clip_records:
            clip_file = record["path"]
            if isinstance(clip_file, Path) and clip_file.exists():
                clip_file.unlink()
            record["file"] = merged_path.name

    # --- Manifest ---
    for record in clip_records:
        record.pop("path", None)
    manifest["clips"] = clip_records
    if merged_path:
        manifest["merged"] = merged_path.name
        manifest["usage"] = (
            "Load the merged .glb once; each clip is a named animation group "
            "(Babylon: scene.animationGroups, three: gltf.animations)."
        )

    manifest_path = out_dir / f"{name}_animations.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    # --- Output (machine-readable on stdout) ---
    print(str(merged_path or rigged_path))
    print(f"rig_task_id={rig_task_id}", file=sys.stderr)
    print(f"Rigged character: {rigged_path}", file=sys.stderr)
    if merged_path:
        print(f"Merged animations: {merged_path}", file=sys.stderr)
    for record in clip_records:
        print(f"  clip {record['name']} -> {record['file']}", file=sys.stderr)
    print(f"Manifest: {manifest_path}", file=sys.stderr)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
