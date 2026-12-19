#!/usr/bin/env python3
"""
Reduce texture sizes inside a GLB file.

Standalone script — can be used independently or called by the Meshy
image-to-3D script as a post-processing step.

Requires: pygltflib, Pillow

Usage:
    python opencode_reduce_glb_textures.py input.glb output.glb [--max-size 512]
    python opencode_reduce_glb_textures.py input.glb output.glb --format jpeg [--jpeg-quality 85]
"""

from __future__ import annotations

import argparse
import io
import sys
from pathlib import Path

from PIL import Image as PILImage
from pygltflib import GLTF2


def reduce_glb_textures(
    input_path: str | Path,
    output_path: str | Path,
    max_size: int = 512,
    target_format: str = "original",
    jpeg_quality: int = 85,
) -> dict[str, object]:
    """Resize all textures in a GLB so no dimension exceeds *max_size*.

    *target_format* can be ``"original"`` (keep current format), ``"jpeg"``,
    or ``"png"``.  When converting to JPEG, images with an alpha channel are
    flattened onto a white background.

    Returns a summary dict with per-image stats.
    """
    gltf = GLTF2.load(str(input_path))
    blob = bytearray(gltf.binary_blob())

    if not gltf.images:
        print("No embedded images found — nothing to do.", file=sys.stderr)
        gltf.save_binary(str(output_path))
        return {"images": []}

    # Map bufferView index -> Image object for quick lookup
    bv_to_image = {
        img.bufferView: img for img in gltf.images if img.bufferView is not None
    }
    image_bv_indices = set(bv_to_image)

    stats: list[dict[str, object]] = []
    new_blob = bytearray()

    for bv_idx, bv in enumerate(gltf.bufferViews):
        data = blob[bv.byteOffset : bv.byteOffset + bv.byteLength]

        if bv_idx in image_bv_indices:
            img_obj = bv_to_image[bv_idx]
            original_size = len(data)

            pil_img = PILImage.open(io.BytesIO(data))
            orig_w, orig_h = pil_img.size

            # Determine target dimensions
            if orig_w > max_size or orig_h > max_size:
                scale = max_size / max(orig_w, orig_h)
                new_w = int(orig_w * scale)
                new_h = int(orig_h * scale)
                pil_img = pil_img.resize((new_w, new_h), PILImage.LANCZOS)
            else:
                new_w, new_h = orig_w, orig_h

            # Decide output format
            buf = io.BytesIO()
            mime = img_obj.mimeType or "image/png"

            if target_format == "jpeg":
                fmt = "JPEG"
                mime = "image/jpeg"
                # JPEG can't store alpha — flatten onto white background
                if pil_img.mode in ("RGBA", "LA", "PA"):
                    background = PILImage.new("RGB", pil_img.size, (255, 255, 255))
                    background.paste(pil_img, mask=pil_img.split()[-1])
                    pil_img = background
                elif pil_img.mode != "RGB":
                    pil_img = pil_img.convert("RGB")
                buf_kwargs = {"quality": jpeg_quality}
            elif target_format == "png":
                fmt = "PNG"
                mime = "image/png"
                buf_kwargs = {}
            else:
                # Keep original format
                if mime == "image/jpeg":
                    fmt = "JPEG"
                    if pil_img.mode == "RGBA":
                        fmt = "PNG"
                        mime = "image/png"
                    buf_kwargs = {"quality": jpeg_quality} if fmt == "JPEG" else {}
                else:
                    fmt = "PNG"
                    buf_kwargs = {}

            img_obj.mimeType = mime

            pil_img.save(buf, format=fmt, **buf_kwargs)
            data = buf.getvalue()

            stat = {
                "index": bv_idx,
                "original": f"{orig_w}x{orig_h}",
                "reduced": f"{new_w}x{new_h}",
                "original_bytes": original_size,
                "reduced_bytes": len(data),
            }
            stats.append(stat)
            print(
                f"  image bufferView[{bv_idx}]: "
                f"{orig_w}x{orig_h} -> {new_w}x{new_h}  "
                f"({original_size / 1024:.0f} KB -> {len(data) / 1024:.0f} KB)",
                file=sys.stderr,
            )

        # Update bufferView offset and length
        bv.byteOffset = len(new_blob)
        bv.byteLength = len(data)
        new_blob.extend(data)

        # GLB spec: 4-byte alignment padding
        padding = (-len(data)) % 4
        new_blob.extend(b"\x00" * padding)

    gltf.set_binary_blob(bytes(new_blob))
    gltf.buffers[0].byteLength = len(new_blob)
    gltf.save_binary(str(output_path))

    total_orig = sum(s["original_bytes"] for s in stats)
    total_new = sum(s["reduced_bytes"] for s in stats)
    if total_orig:
        print(
            f"\n  Textures: {total_orig / 1024:.0f} KB -> {total_new / 1024:.0f} KB "
            f"({total_new / total_orig * 100:.0f}%)",
            file=sys.stderr,
        )

    return {"images": stats}


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(
        description="Reduce texture sizes inside a GLB file."
    )
    parser.add_argument("input", help="Path to the input .glb file")
    parser.add_argument("output", help="Path for the output .glb file")
    parser.add_argument(
        "--max-size",
        type=int,
        default=512,
        help="Maximum texture dimension in pixels (default: 512)",
    )
    parser.add_argument(
        "--format",
        choices=["original", "jpeg", "png"],
        default="original",
        dest="target_format",
        help="Output format for textures: keep 'original', convert to 'jpeg', "
        "or convert to 'png' (default: original)",
    )
    parser.add_argument(
        "--jpeg-quality",
        type=int,
        default=85,
        help="JPEG quality 1-95 (default: 85). Only used when format is 'jpeg' "
        "or when the original format is already JPEG.",
    )
    args = parser.parse_args(argv)

    input_path = Path(args.input)
    if not input_path.exists():
        print(f"Error: {input_path} does not exist.", file=sys.stderr)
        sys.exit(1)

    fmt_label = args.target_format.upper() if args.target_format != "original" else "original"
    print(f"Reducing textures in {input_path} (max {args.max_size}px, format: {fmt_label})...", file=sys.stderr)
    reduce_glb_textures(
        input_path,
        args.output,
        max_size=args.max_size,
        target_format=args.target_format,
        jpeg_quality=args.jpeg_quality,
    )
    print(f"Saved to {args.output}", file=sys.stderr)


if __name__ == "__main__":
    main()
