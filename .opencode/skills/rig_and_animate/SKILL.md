---
name: rig_and_animate
description: Auto-rig a humanoid 3D character with Meshy and apply animation clips (idle, walk, run, attack, dance, ...), returning a single browser-ready GLB with all clips. Use after generating a character with image_to_3d, or on any existing textured humanoid GLB. Reads the Meshy API key from the OpenCode secrets directory.
license: MIT
compatibility: opencode
metadata:
  tools: bash, read, write, skill
---

# Rig and Animate a Humanoid Character (Meshy)

## What this skill does

Turns a static humanoid mesh into an animated, game-ready character:

1. **Auto-rigging** - Meshy estimates the pose, builds a skeleton, and skins the
   mesh to it.
2. **Animation** - one or more clips from Meshy's library of ~680 motions are
   retargeted onto that skeleton.
3. **Packing** - all clips are merged into **one** GLB that holds a single copy
   of the mesh plus every clip as a named animation group, then the textures are
   shrunk. This is the format a browser game should load.

Run the helper script:

```
python3 .opencode/scripts/opencode_meshy_rig_animate.py \
  --model "<PATH_TO_TEXTURED_HUMANOID_GLB>" \
  --out-dir "<OUTPUT_DIR>" \
  --name "<CHARACTER_NAME>" \
  --animations "Idle,Casual_Walk,RunFast,Simple_Kick" \
  --merge
```

## Hard requirements (rigging fails otherwise)

Meshy's auto-rigging only handles **standard humanoid (bipedal)** characters.
Check these *before* spending credits:

- The mesh must be **textured**. Untextured meshes are rejected.
- The body must be a clear biped with separable limbs - no blobs, no quadrupeds,
  no vehicles, no props.
- Input must be **`.glb`**.
- When passing a model by URL or local file, the character's face must point
  along **+Z** (the standard glTF forward direction). Other orientations fail
  pose estimation with a `422`.
- Max **300,000 faces**. The script estimates the triangle count of a local
  `--model` and refuses early if it is over the limit; reduce it first with
  `.opencode/scripts/decimate_glbs.py` or Meshy's Remesh API.
- An A-pose or T-pose input rigs far more reliably than a dynamic pose.

If the user's subject is not a biped, say so instead of burning credits.

## Workflow

### Step 1 - Get a rigged-ready character

Either the user supplies a textured humanoid GLB, or you generate one first with
the **image_to_3d** skill. When generating for rigging, prompt for a character in
a **T-pose or A-pose, arms out, facing the camera**, and keep textures enabled
(`--no-texture` would make the model unriggable).

Two ways to hand the model to the rigger:

- `--input-task-id <meshy_task_id>` - **preferred** when the model came from a
  Meshy Image-to-3D task. Meshy reuses the asset server-side, so nothing is
  uploaded and orientation is already correct.
- `--model <path.glb>` - a local file, sent as a base64 data URI.

### Step 2 - Pick the animations

Browse the bundled library (no API key or network needed):

```
python3 .opencode/scripts/opencode_meshy_rig_animate.py --list-animations --search walk
python3 .opencode/scripts/opencode_meshy_rig_animate.py --list-animations --category Fighting
```

Categories: `DailyActions`, `WalkAndRun`, `Fighting`, `BodyMovements`, `Dancing`.
Pass clips by name or by numeric action id: `--animations "Idle,Casual_Walk,92"`.

Names ending in `_inplace` keep the character at the origin - **use those for
character controllers** where your game code moves the character, otherwise the
clip's root motion will fight your movement code.

A good default set for a playable character:
`Idle,Casual_Walk,RunFast,Happy_jump_f,Hit_Reaction,Dead`

### Step 3 - Run the script and wire it up

Each clip is a separate Meshy task and costs credits, so only request what the
game actually uses. With `--merge` the result is one GLB:

```js
// Babylon: every clip is an AnimationGroup named exactly as in the manifest
const result = await BABYLON.SceneLoader.ImportMeshAsync("", "", "hero.glb", scene);
result.animationGroups.forEach((g) => g.stop());
scene.getAnimationGroupByName("Idle").play(true);
```

The manifest `<name>_animations.json` lists every clip name, its action id, and
the Meshy task ids, so a later run can add clips with `--rig-task-id` without
re-rigging.

## Parameters

| Flag | Default | Description |
|------|---------|-------------|
| `--model` | - | Local textured humanoid `.glb` to rig |
| `--model-url` | - | Publicly reachable `.glb` URL to rig |
| `--input-task-id` | - | Rig the output of a previous Meshy task (e.g. image-to-3d) |
| `--rig-task-id` | - | Skip rigging; add clips to an existing successful rig |
| `--out-dir` | (required) | Directory for the results |
| `--name` | input stem or `character` | Base name for the output files |
| `--animations` | (none) | Comma-separated clip names and/or action ids |
| `--basic-animations` | off | Also download the walking/running clips bundled free with the rig |
| `--height-meters` | `1.7` | Approximate character height; improves rig scaling |
| `--texture-image` | - | Optional UV-unwrapped base color `.png` to aid rigging |
| `--format` | `glb` | `glb` or `fbx` |
| `--fps` | - | `24`/`25`/`30`/`60`. Meshy only returns the re-timed file as FBX, so this is ignored for `glb` |
| `--merge` | off | Merge all clips into one GLB with a single mesh copy (GLB only) |
| `--keep-clip-files` | off | Keep the per-clip files after merging |
| `--no-optimize-textures` | off | Skip texture shrinking |
| `--max-texture-size` | `512` | Max texture dimension when optimizing |
| `--poll-interval` | `5` | Seconds between status polls |
| `--timeout` | `900` | Max seconds to wait per stage |

Exactly one of `--model`, `--model-url`, `--input-task-id`, `--rig-task-id` is required.

## Outputs

Written into `--out-dir`:

- `<name>_rigged.glb` - the rigged character in its bind pose, no clips
- `<name>.glb` - all clips merged into one file (with `--merge`)
- `<name>_<Clip>.glb` - one file per clip (without `--merge`, or with `--keep-clip-files`)
- `<name>_animations.json` - manifest: clip names, action ids, rig/animation task ids

`stdout` prints the single most useful path (the merged GLB, else the rigged
character). Progress and task ids go to `stderr`.

## Why `--merge` matters

Meshy returns a **full copy of the skinned mesh and its textures with every
clip**. Six clips means six copies of the character - tens of megabytes over the
wire for a feed that must start fast on mobile. `--merge` keeps the mesh from the
first clip and copies only the animation curves from the rest
(`.opencode/scripts/opencode_merge_glb_animations.py`, usable standalone).

The merger matches channels by bone name and refuses to merge files from
different skeletons, so only ever merge clips from **one** rigging task.

## Secrets / API key location

Same key as the `image_to_3d` skill:

- `${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/meshy_api_key`

One line, e.g. `msy_...`. Falls back to the `MESHY_API_KEY` environment variable.

## Behavior rules

- Never print API keys.
- Rigging and each animation clip cost credits. Confirm the clip list with the
  user before requesting a large batch, and never silently retry a failed task.
- Do not request clips the game will not use.
- On success, report: the rig task id, the merged/rigged file paths, and the list
  of clip names the game can play.
- On `422 Unprocessable Entity`, the model is not a usable humanoid - report that
  and suggest regenerating the character in a clean A-pose rather than retrying.
- If the run times out, the tasks usually still finish; re-run with
  `--rig-task-id` to pick the results back up instead of paying twice.

## Maintenance — there are two copies of this skill

This one is developer tooling for OpenCode running locally in this repo. The
generation agent uses the copy in `docker/opencode/skills/rig_and_animate/`,
which is the one baked into both agent images.

They differ deliberately, in two places, and the differences must not be
cross-pasted:

- **Credentials.** This copy reads the key from the OpenCode secrets directory.
  The container copy uses `MESHY_BASE_URL` (Envoy proxy, key never enters the
  container) or `MESHY_API_KEY`.
- **The feature gate.** The container copy refuses to run unless
  `CHARACTER_ANIMATE_ENABLED=true`, set per job from the `characterAnimation`
  feature flag. This copy has no gate — there is no creator to resolve a flag
  against locally.

`opencode_merge_glb_animations.py` and `meshy_animation_library.json` are
byte-identical in both trees and can be copied across directly.

## Dependencies

- Python 3.9+ (the script and the merger are stdlib-only)
- `pip install pygltflib Pillow` - only for the texture optimization step; it is
  skipped with a warning if missing
- Optional: the `image_to_3d` skill, to create the character in the first place
