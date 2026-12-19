---
name: image_to_3d
description: Generate a 3D model (GLB/FBX/OBJ/USDZ) from an image or description. First generates a clean frontal isometric reference image using OpenAI, then sends it to Meshy's Image-to-3D API. Reads API keys from the OpenCode secrets directory.
license: MIT
compatibility: opencode
metadata:
  tools: bash, read, write, skill
---

# Image to 3D Model (Meshy)

## What this skill does
When the user asks to create a 3D model from an image or description:

1) First, invoke the **image_gen_save** skill to generate a clean, frontal isometric reference image suitable for 3D conversion. The prompt should describe the subject from the screenshot as a **clean frontal isometric view on a plain white background, centered, no text, no UI, game-asset style**. Save this intermediate image to a temporary path next to the final output.

2) Then, run the Meshy helper script to convert that image into a 3D model:
   ```
   python3 .opencode/scripts/opencode_meshy_image_to_3d.py \
     --image "<PATH_TO_ISOMETRIC_IMAGE>" \
     --out "<OUTPUT_PATH>" \
     [--format glb] \
     [--model-type smart-topology] \
     [--ai-model meshy-t2] \
     [--target-polycount 4000] \
     [--enable-pbr] \
     [--no-texture] \
     [--no-moderation] \
     [--poll-interval 10] \
     [--timeout 600]
   ```

   The defaults target the **Smart Topology T2 low-poly model**: clean topology,
   natively separated parts, triangle output, and a directly generated face count
   (no remesh pass). This is the right choice for browser game assets.

## Workflow

### Step 1 - Generate the isometric reference image

Load the `image_gen_save` skill and use it to generate a clean isometric reference image. The prompt you construct should:
- Describe the subject from the user's image/description
- Specify: "frontal isometric view, centered on a plain white background, no text, no UI elements, clean edges, suitable for 3D model generation, game asset style"
- Use `--background opaque` and `--size 1024x1024` and `--quality high`
- Save to a temp path like `<output_dir>/<name>_isometric_ref.png`

### Step 2 - Convert to 3D with Meshy

Run the helper script with the generated isometric image as input. The script will:
1. Read the Meshy API key from secrets
2. Base64-encode the image and submit it as a data URI
3. Create an Image-to-3D task via the Meshy API
4. Poll until the task completes (SUCCEEDED/FAILED)
5. Download the resulting 3D model file to the output path
6. **Automatically optimize GLB textures** — embedded textures are resized to 512x512 max and converted to JPEG (quality 85) for smaller file sizes. This only applies to GLB format; other formats (FBX, OBJ, USDZ) are not post-processed.
7. Print the final saved path on success

### Step 3 (optional) - Rig and animate a humanoid character

If the subject is a **humanoid character** and the user wants it to move, hand
the result to the **rig_and_animate** skill, which auto-rigs the mesh and applies
animation clips (idle, walk, run, attack, dance, ...).

Two things matter for that to work, and they must be decided *here* in step 1:
- Generate the character in a **T-pose or A-pose, arms out, facing the camera**.
- Keep textures on - `--no-texture` produces a model Meshy refuses to rig.

Pass the Meshy task id printed by this script (`task_id=...` on stderr) straight
through, so nothing has to be re-uploaded:

```
python3 .opencode/scripts/opencode_meshy_rig_animate.py \
  --input-task-id "<TASK_ID_FROM_THIS_SCRIPT>" \
  --out-dir "<OUTPUT_DIR>" --name "<CHARACTER_NAME>" \
  --animations "Idle,Casual_Walk,RunFast" --merge
```

### Parameters

| Flag | Default | Description |
|------|---------|-------------|
| `--image` | (required) | Path to the input image file |
| `--out` | (required) | Where to save the 3D model file |
| `--format` | `glb` | Output format: `glb`, `fbx`, `obj`, `usdz`. Only this format is generated (`target_formats`) |
| `--model-type` | `smart-topology` | Mesh generation type: `smart-topology` (T-series low-poly) or `standard` |
| `--ai-model` | `meshy-t2` | Meshy AI model. `meshy-t2`/`meshy-t1` with `smart-topology`; `meshy-5`/`meshy-6`/`latest` with `standard` |
| `--target-polycount` | `4000` | Target face count. 100-15000 for `smart-topology`, 100-300000 for `standard` |
| `--enable-pbr` | off | Generate PBR maps (metallic, roughness, normal) |
| `--no-texture` | off | Skip texture generation (mesh only) |
| `--no-moderation` | off | Disable input content moderation (moderation is **on** by default) |
| `--poll-interval` | `10` | Seconds between status polls |
| `--timeout` | `600` | Max seconds to wait for completion |

## Secrets / API key location

This skill expects the Meshy API key in the OpenCode config directory under:

- `${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/meshy_api_key`

The file must contain ONLY the API key (one line, e.g. `msy_...`).

Fallbacks:
- If the file is missing, the script will use `MESHY_API_KEY` from the environment.

The image generation step also requires the OpenAI API key (see the `image_gen_save` skill).

## Behavior rules
- Never print API keys.
- Always create parent directories for the output path if needed.
- If the user gives a path without an extension, append the chosen format extension (e.g. `.glb`).
- On success, respond with:
  - The path to the generated isometric reference image
  - The path to the final 3D model file
  - The Meshy task ID (for reference)
- If the Meshy task fails, report the error message from the API.
- The script has a configurable timeout (default 10 minutes). Inform the user if the task times out - they can re-check using the task ID.

## Quick setup commands
- Create skill dir:
  `mkdir -p .opencode/skills/image_to_3d`
- Create script dir:
  `mkdir -p .opencode/scripts`
- Create secrets dir:
  `mkdir -p ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets`
- Put Meshy key in:
  `echo "msy_YOUR_KEY_HERE" > ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/meshy_api_key`
  `chmod 600 ${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}/secrets/meshy_api_key`

## Related skills
- `image_gen_save` - generates the isometric reference image (step 1)
- `rig_and_animate` - auto-rigs and animates humanoid characters produced here

## Dependencies
- Python 3.9+ (the Meshy script itself is stdlib-only - it calls the REST API via `urllib`)
- `pip install pygltflib Pillow` for the GLB texture optimization step (skipped with a warning if missing)
- The `image_gen_save` skill (for generating the isometric reference image)
- The `openai` Python package (used by the image_gen_save skill)
