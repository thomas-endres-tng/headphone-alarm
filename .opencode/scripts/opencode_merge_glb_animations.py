#!/usr/bin/env python3
"""
Merge animation clips from several GLB files into a single GLB.

Meshy returns one GLB per animation, and every one of them embeds a full copy
of the skinned mesh and its textures.  For a browser game that is wasteful:
N animations means N copies of the same character.  This script keeps the mesh
from the first (base) file and copies only the *animation clips* out of the
remaining files, producing one GLB with one mesh and N named clips - which is
what Babylon/three expect (`scene.animationGroups`).

The inputs must all be rigged from the same skeleton (i.e. all produced from
one Meshy rigging task).  Channels are remapped by node name; if the files
carry no usable node names the script falls back to identity index mapping,
but only when the node lists are structurally identical.

Standalone, stdlib only - no pygltflib/Pillow needed.

Usage:
    python opencode_merge_glb_animations.py out.glb base.glb extra1.glb ...
    python opencode_merge_glb_animations.py out.glb a.glb b.glb --names Idle,Walk
"""

from __future__ import annotations

import argparse
import json
import struct
import sys
from pathlib import Path

GLB_MAGIC = 0x46546C67  # 'glTF'
CHUNK_JSON = 0x4E4F534A  # 'JSON'
CHUNK_BIN = 0x004E4942  # 'BIN\0'

COMPONENT_SIZES = {
    5120: 1,  # BYTE
    5121: 1,  # UNSIGNED_BYTE
    5122: 2,  # SHORT
    5123: 2,  # UNSIGNED_SHORT
    5125: 4,  # UNSIGNED_INT
    5126: 4,  # FLOAT
}

TYPE_COMPONENT_COUNTS = {
    "SCALAR": 1,
    "VEC2": 2,
    "VEC3": 3,
    "VEC4": 4,
    "MAT2": 4,
    "MAT3": 9,
    "MAT4": 16,
}


class MergeError(RuntimeError):
    """Raised when the input files cannot be merged safely."""


# --------------------------------------------------------------------------- #
# GLB container I/O
# --------------------------------------------------------------------------- #


def read_glb(path: Path) -> tuple[dict, bytearray]:
    """Parse a binary glTF file into its JSON chunk and its BIN chunk."""
    raw = path.read_bytes()
    if len(raw) < 12:
        raise MergeError(f"{path} is too small to be a GLB file.")

    magic, version, total_length = struct.unpack_from("<III", raw, 0)
    if magic != GLB_MAGIC:
        raise MergeError(
            f"{path} is not a binary GLB (bad magic). "
            "Only .glb files are supported."
        )
    if version != 2:
        raise MergeError(f"{path} uses glTF version {version}; only 2 is supported.")
    if total_length > len(raw):
        # Tolerate trailing truncation info but do not read past the buffer.
        total_length = len(raw)

    gltf: dict | None = None
    binary = bytearray()

    offset = 12
    while offset + 8 <= total_length:
        chunk_length, chunk_type = struct.unpack_from("<II", raw, offset)
        offset += 8
        chunk = raw[offset : offset + chunk_length]
        offset += chunk_length
        # Chunks are 4-byte aligned; the length already accounts for padding.
        if chunk_type == CHUNK_JSON and gltf is None:
            gltf = json.loads(chunk.decode("utf-8"))
        elif chunk_type == CHUNK_BIN and not binary:
            binary = bytearray(chunk)

    if gltf is None:
        raise MergeError(f"{path} has no JSON chunk.")
    return gltf, binary


def write_glb(path: Path, gltf: dict, binary: bytes) -> None:
    """Write a JSON document and a binary blob back out as a GLB file."""
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    json_bytes += b" " * ((-len(json_bytes)) % 4)

    bin_bytes = bytes(binary)
    bin_bytes += b"\x00" * ((-len(bin_bytes)) % 4)

    total = 12 + 8 + len(json_bytes)
    if bin_bytes:
        total += 8 + len(bin_bytes)

    out = bytearray()
    out += struct.pack("<III", GLB_MAGIC, 2, total)
    out += struct.pack("<II", len(json_bytes), CHUNK_JSON)
    out += json_bytes
    if bin_bytes:
        out += struct.pack("<II", len(bin_bytes), CHUNK_BIN)
        out += bin_bytes

    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bytes(out))


# --------------------------------------------------------------------------- #
# Accessor copying
# --------------------------------------------------------------------------- #


def _element_size(accessor: dict) -> int:
    try:
        comp = COMPONENT_SIZES[accessor["componentType"]]
    except KeyError:
        raise MergeError(f"Unknown componentType {accessor.get('componentType')!r}.")
    try:
        count = TYPE_COMPONENT_COUNTS[accessor["type"]]
    except KeyError:
        raise MergeError(f"Unknown accessor type {accessor.get('type')!r}.")
    return comp * count


def _read_accessor_bytes(src_gltf: dict, src_bin: bytes, accessor: dict) -> bytes:
    """Return the accessor's data, de-interleaved and tightly packed."""
    bv_index = accessor.get("bufferView")
    if bv_index is None:
        # Accessor with no bufferView reads as zeroes; nothing to copy.
        return b""

    buffer_view = src_gltf["bufferViews"][bv_index]
    if buffer_view.get("buffer", 0) != 0:
        raise MergeError(
            "Animation data lives in a non-embedded buffer; "
            "only single-buffer GLB files are supported."
        )

    elem_size = _element_size(accessor)
    count = accessor["count"]
    stride = buffer_view.get("byteStride") or elem_size
    start = buffer_view.get("byteOffset", 0) + accessor.get("byteOffset", 0)

    if stride == elem_size:
        return bytes(src_bin[start : start + elem_size * count])

    packed = bytearray()
    for i in range(count):
        chunk_start = start + i * stride
        packed += src_bin[chunk_start : chunk_start + elem_size]
    return bytes(packed)


def _copy_accessor(
    src_gltf: dict,
    src_bin: bytes,
    accessor_index: int,
    dst_gltf: dict,
    dst_bin: bytearray,
) -> int:
    """Copy one accessor (and its data) into the destination; return its index."""
    accessor = src_gltf["accessors"][accessor_index]
    if "sparse" in accessor:
        raise MergeError(
            "Sparse accessors in animation data are not supported by the merger."
        )

    new_accessor = {
        key: value
        for key, value in accessor.items()
        if key not in ("bufferView", "byteOffset")
    }

    data = _read_accessor_bytes(src_gltf, src_bin, accessor)
    if data:
        dst_bin += b"\x00" * ((-len(dst_bin)) % 4)
        byte_offset = len(dst_bin)
        dst_bin += data

        dst_gltf.setdefault("bufferViews", []).append(
            {"buffer": 0, "byteOffset": byte_offset, "byteLength": len(data)}
        )
        new_accessor["bufferView"] = len(dst_gltf["bufferViews"]) - 1
        new_accessor["byteOffset"] = 0

    dst_gltf.setdefault("accessors", []).append(new_accessor)
    return len(dst_gltf["accessors"]) - 1


# --------------------------------------------------------------------------- #
# Node mapping
# --------------------------------------------------------------------------- #


def _build_node_map(base_gltf: dict, src_gltf: dict, label: str) -> dict[int, int]:
    """Map source node indices onto base node indices, preferring node names."""
    base_nodes = base_gltf.get("nodes", [])
    src_nodes = src_gltf.get("nodes", [])

    name_to_base: dict[str, int] = {}
    duplicates: set[str] = set()
    for index, node in enumerate(base_nodes):
        name = node.get("name")
        if not name:
            continue
        if name in name_to_base:
            duplicates.add(name)
        else:
            name_to_base[name] = index

    mapping: dict[int, int] = {}
    for index, node in enumerate(src_nodes):
        name = node.get("name")
        if name and name in name_to_base and name not in duplicates:
            mapping[index] = name_to_base[name]

    # Only the nodes an animation actually drives have to be mappable; extra
    # cameras, lights or helper nodes in one file are irrelevant to the merge.
    targeted: set[int] = set()
    for animation in src_gltf.get("animations") or []:
        for channel in animation.get("channels", []):
            node_index = (channel.get("target") or {}).get("node")
            if node_index is not None:
                targeted.add(node_index)

    unmapped = sorted(targeted - mapping.keys())
    if not unmapped:
        return mapping

    # Identity mapping is only defensible when name matching found nothing at
    # all (i.e. the files carry no usable node names) and the node lists line
    # up. Falling back after a *partial* match would silently bind curves to
    # the wrong bones, which is worse than refusing.
    if not mapping and len(src_nodes) == len(base_nodes):
        print(
            f"  Warning: {label}: no node names to match on; falling back to "
            "identity index mapping (node counts are identical).",
            file=sys.stderr,
        )
        return {i: i for i in range(len(src_nodes))}

    def describe(index: int) -> str:
        if 0 <= index < len(src_nodes):
            return src_nodes[index].get("name") or f"<unnamed #{index}>"
        return f"<out-of-range #{index}>"

    names = [describe(i) for i in unmapped]
    raise MergeError(
        f"{label}: cannot map {len(unmapped)} animated node(s) onto the base "
        f"skeleton: {', '.join(names[:5])}"
        f"{' ...' if len(names) > 5 else ''}. "
        "The inputs must all come from the same rigging task."
    )


def _ensure_animation_input_bounds(gltf: dict, binary: bytes) -> int:
    """Give every animation input accessor the min/max the spec requires.

    glTF mandates `min`/`max` on animation sampler *input* accessors, and some
    loaders reject a clip without them. Meshy's exporter sets them, but a
    sloppy input file should not produce an invalid merged file, so fill in
    anything missing. Returns how many accessors were fixed.
    """
    fixed = 0
    for animation in gltf.get("animations") or []:
        for sampler in animation.get("samplers", []):
            accessor = gltf["accessors"][sampler["input"]]
            if "min" in accessor and "max" in accessor:
                continue
            if accessor.get("componentType") != 5126 or accessor.get("type") != "SCALAR":
                continue
            data = _read_accessor_bytes(gltf, binary, accessor)
            if not data:
                continue
            values = struct.unpack(f"<{len(data) // 4}f", data)
            if not values:
                continue
            accessor["min"] = [min(values)]
            accessor["max"] = [max(values)]
            fixed += 1
    return fixed


def _unique_name(existing: set[str], candidate: str) -> str:
    name = candidate or "Animation"
    if name not in existing:
        return name
    suffix = 2
    while f"{name}_{suffix}" in existing:
        suffix += 1
    return f"{name}_{suffix}"


# --------------------------------------------------------------------------- #
# Merge
# --------------------------------------------------------------------------- #


def merge_glb_animations(
    output_path: str | Path,
    input_paths: list[str | Path],
    clip_names: list[str] | None = None,
) -> dict[str, object]:
    """Merge the animations of *input_paths* into a copy of the first file.

    *clip_names* optionally renames the clip taken from each input file, index
    for index.  Returns a summary dict with the final clip names.
    """
    if not input_paths:
        raise MergeError("No input files given.")

    paths = [Path(p) for p in input_paths]
    for path in paths:
        if not path.exists():
            raise MergeError(f"Input file not found: {path}")

    base_gltf, base_bin = read_glb(paths[0])
    if not base_gltf.get("buffers"):
        raise MergeError(f"{paths[0]} has no buffer; nothing to merge into.")
    if base_gltf["buffers"][0].get("uri"):
        raise MergeError(
            f"{paths[0]} references an external buffer; only self-contained "
            "GLB files are supported."
        )

    base_gltf.setdefault("animations", [])
    used_names: set[str] = set()

    def rename(anim_index_in_base: int, source_index: int) -> None:
        desired = None
        if clip_names and source_index < len(clip_names) and clip_names[source_index]:
            desired = clip_names[source_index]
        current = base_gltf["animations"][anim_index_in_base].get("name")
        final = _unique_name(used_names, desired or current or "Animation")
        base_gltf["animations"][anim_index_in_base]["name"] = final
        used_names.add(final)

    # The base file keeps its own clips; only the first one is renameable.
    for anim_index in range(len(base_gltf["animations"])):
        if anim_index == 0:
            rename(anim_index, 0)
        else:
            current = base_gltf["animations"][anim_index].get("name")
            final = _unique_name(used_names, current or "Animation")
            base_gltf["animations"][anim_index]["name"] = final
            used_names.add(final)

    for source_index, path in enumerate(paths[1:], start=1):
        src_gltf, src_bin = read_glb(path)
        animations = src_gltf.get("animations") or []
        if not animations:
            print(f"  Warning: {path.name} has no animation clip; skipped.", file=sys.stderr)
            continue

        node_map = _build_node_map(base_gltf, src_gltf, path.name)

        for local_index, animation in enumerate(animations):
            new_samplers = []
            for sampler in animation.get("samplers", []):
                new_sampler = {
                    "input": _copy_accessor(
                        src_gltf, src_bin, sampler["input"], base_gltf, base_bin
                    ),
                    "output": _copy_accessor(
                        src_gltf, src_bin, sampler["output"], base_gltf, base_bin
                    ),
                }
                if "interpolation" in sampler:
                    new_sampler["interpolation"] = sampler["interpolation"]
                new_samplers.append(new_sampler)

            new_channels = []
            for channel in animation.get("channels", []):
                target = dict(channel.get("target", {}))
                src_node = target.get("node")
                if src_node is not None:
                    if src_node not in node_map:
                        raise MergeError(
                            f"{path.name}: animation targets node #{src_node}, "
                            "which has no counterpart in the base file."
                        )
                    target["node"] = node_map[src_node]
                new_channels.append({"sampler": channel["sampler"], "target": target})

            new_animation: dict[str, object] = {
                "samplers": new_samplers,
                "channels": new_channels,
            }
            for key in ("extensions", "extras"):
                if key in animation:
                    new_animation[key] = animation[key]

            base_gltf["animations"].append(new_animation)
            added_index = len(base_gltf["animations"]) - 1
            if local_index == 0:
                rename(added_index, source_index)
            else:
                final = _unique_name(used_names, animation.get("name") or "Animation")
                base_gltf["animations"][added_index]["name"] = final
                used_names.add(final)

    fixed = _ensure_animation_input_bounds(base_gltf, base_bin)
    if fixed:
        print(
            f"  Added the required min/max to {fixed} animation input accessor(s).",
            file=sys.stderr,
        )

    base_bin += b"\x00" * ((-len(base_bin)) % 4)
    base_gltf["buffers"][0]["byteLength"] = len(base_bin)

    out_path = Path(output_path)
    write_glb(out_path, base_gltf, base_bin)

    names = [a.get("name", "") for a in base_gltf["animations"]]
    print(
        f"  Merged {len(paths)} file(s) -> {len(names)} clip(s): {', '.join(names)}",
        file=sys.stderr,
    )
    return {"output": str(out_path), "clips": names}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description=(
            "Merge animation clips from several same-skeleton GLB files into "
            "one GLB that keeps a single copy of the mesh."
        )
    )
    parser.add_argument("output", help="Path for the merged .glb file")
    parser.add_argument(
        "inputs",
        nargs="+",
        help="Input .glb files. The first one provides the mesh and skeleton.",
    )
    parser.add_argument(
        "--names",
        default="",
        help=(
            "Comma-separated clip names, one per input file, applied in order. "
            "Leave an entry empty to keep the original clip name."
        ),
    )
    args = parser.parse_args(argv)

    clip_names = [n.strip() for n in args.names.split(",")] if args.names else None

    try:
        merge_glb_animations(args.output, args.inputs, clip_names)
    except MergeError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    print(args.output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
