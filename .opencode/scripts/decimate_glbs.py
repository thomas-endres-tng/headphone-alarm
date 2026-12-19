#!/usr/bin/env python3
"""
Static GLB decimation script.
Loads each GLB from originals backup, applies iterative Fast Quadric Mesh
Reduction (pyfqmr) until the target face count is reached, and writes
decimated GLBs back. Originals are backed up to assets/models/originals/
on first run.
"""

import os
import shutil
import sys
import trimesh
import numpy as np

try:
    import pyfqmr
except ImportError:
    print("ERROR: pyfqmr not installed. Run: pip install pyfqmr")
    sys.exit(1)

MODELS_DIR = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models")
BACKUP_DIR = os.path.join(MODELS_DIR, "originals")

# Absolute target face count per asset.
# These are small game objects viewed from a top-down camera at distance.
TARGET_FACES = {
    "radar-station": 5000,
    "fuel-depot": 5000,
    "aa-turret": 5000,
    "patrol-tank": 5000,
    "sam-launcher": 5000,
    "rocks-a": 2000,
    "rocks-b": 2000,
    "bunker-a": 3000,
    "bunker-b": 3000,
    "rocket": 1500,
    "landing-pad": 3000,
    "helicopter-body": 8000,
    "helicopter-blades": 4000,
}

MAX_PASSES = 6
# Stop iterating when within this tolerance of target
TOLERANCE = 1.15  # 15% above target is acceptable


def decimate_iterative(vertices, faces, target_faces):
    """
    Run pyfqmr iteratively until face count converges near the target.
    A single pass often only reduces ~95%, so multiple passes are needed
    for heavy reduction (e.g. 1M -> 5k).
    """
    verts = np.array(vertices, dtype=np.float64)
    fcs = np.array(faces, dtype=np.int32)

    for i in range(MAX_PASSES):
        if len(fcs) <= target_faces * TOLERANCE:
            break
        prev_count = len(fcs)
        s = pyfqmr.Simplify()
        s.setMesh(verts, fcs)
        s.simplify_mesh(
            target_count=target_faces,
            aggressiveness=10,
            preserve_border=False,
            verbose=False,
        )
        verts, fcs, _ = s.getMesh()
        # If no progress was made, stop
        if len(fcs) >= prev_count * 0.99:
            break

    return verts, fcs


def process_glb(name, target_face_count):
    """Load a GLB from originals, decimate all geometries, save back."""
    src = os.path.join(MODELS_DIR, f"{name}.glb")
    backup = os.path.join(BACKUP_DIR, f"{name}.glb")

    if not os.path.exists(src) and not os.path.exists(backup):
        print(f"  SKIP {name}.glb (not found)")
        return

    # Backup original if not already backed up
    if not os.path.exists(backup):
        shutil.copy2(src, backup)
        print(f"  Backed up -> originals/{name}.glb")

    # Always load from the original to avoid cumulative quality loss
    scene = trimesh.load(backup)

    if isinstance(scene, trimesh.Trimesh):
        orig_faces = len(scene.faces)
        target = max(100, min(target_face_count, orig_faces))
        print(f"  {name}: {orig_faces} faces -> target {target}")
        new_verts, new_faces = decimate_iterative(scene.vertices, scene.faces, target)
        new_mesh = trimesh.Trimesh(vertices=new_verts, faces=new_faces, process=False)
        print(f"  {name}: decimated to {len(new_mesh.faces)} faces")
        new_mesh.export(src)

    elif isinstance(scene, trimesh.Scene):
        total_orig = sum(
            len(g.faces)
            for g in scene.geometry.values()
            if isinstance(g, trimesh.Trimesh)
        )
        total_new = 0
        n_geoms = len(scene.geometry)
        new_geometries = {}

        for geom_name, geom in scene.geometry.items():
            if not isinstance(geom, trimesh.Trimesh):
                new_geometries[geom_name] = geom
                continue

            orig_faces = len(geom.faces)
            # Distribute target proportionally across geometries
            proportion = orig_faces / max(1, total_orig)
            geom_target = max(100, int(target_face_count * proportion))

            new_verts, new_faces = decimate_iterative(
                geom.vertices, geom.faces, geom_target
            )
            new_mesh = trimesh.Trimesh(
                vertices=new_verts, faces=new_faces, process=False
            )
            total_new += len(new_mesh.faces)
            new_geometries[geom_name] = new_mesh

        print(
            f"  {name}: {total_orig} total faces -> {total_new} faces ({n_geoms} geometries)"
        )

        for geom_name, new_geom in new_geometries.items():
            scene.geometry[geom_name] = new_geom

        scene.export(src, file_type="glb")
    else:
        print(f"  SKIP {name}: unknown type {type(scene)}")
        return

    orig_size = os.path.getsize(backup)
    new_size = os.path.getsize(src)
    print(
        f"  {name}: {orig_size / 1024 / 1024:.1f} MB -> {new_size / 1024 / 1024:.1f} MB ({new_size / orig_size * 100:.0f}%)"
    )


def main():
    os.makedirs(BACKUP_DIR, exist_ok=True)

    print("Static GLB decimation (iterative)")
    print("=" * 50)

    for name, target in TARGET_FACES.items():
        print(f"\nProcessing {name} (target={target} faces)...")
        try:
            process_glb(name, target)
        except Exception as e:
            print(f"  ERROR: {e}")
            import traceback

            traceback.print_exc()

    print("\n" + "=" * 50)
    print("Done! Originals backed up to assets/models/originals/")


if __name__ == "__main__":
    main()
