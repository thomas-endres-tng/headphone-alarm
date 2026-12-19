---
description: Generate narrated avatar videos for a slide deck using HeyGen
---

Generate talking-avatar videos for each slide in a presentation using HeyGen. Creates one video per slide from a narration YAML, polls for completion, and downloads the results.

**Three modes:**

1. **Stock avatar + TTS** (via fal.ai): Pick a HeyGen avatar by name and a built-in voice. No HeyGen account needed. Uses `fal_api_key`.
2. **Avatar by ID + TTS** (via HeyGen API): Use any avatar by its ID with a HeyGen voice ID. Uses `heygen_api_key`.
3. **Avatar by ID + custom audio** (via HeyGen API): Use any avatar by its ID with pre-generated audio files (e.g. from `/narrate-elevenlabs`). Avatar lip-syncs to the audio. Uses `heygen_api_key`.

**Input**: The argument after `/narrate-heygen` can include the narration YAML path, output directory, avatar name or ID, voice name or ID, and audio file directory. Any missing values will be asked for.

**Steps**

1. **Parse input and fill gaps**

   Extract from the user's input:
   - Narration YAML path (e.g., `presentation/narration.yaml`)
   - Output directory
   - Avatar name or ID
   - Voice name or ID, or audio file directory

   If the narration path or output directory is missing, ask with the **AskUserQuestion tool**.

2. **Read the appropriate API key**
   - Mode 1: `cat ~/.config/opencode/secrets/fal_api_key`
   - Modes 2/3: `cat ~/.config/opencode/secrets/heygen_api_key`

   If the file does not exist, tell the user to create it and stop.

3. **Read the narration YAML and validate it has slides with narration text.**

4. **Select mode, avatar, and voice** (if not provided)

   Determine mode from the input. If an avatar ID (hex string) is provided, use mode 2 or 3 (HeyGen API). If audio files are provided, use mode 3. Otherwise default to mode 1 (fal.ai).

5. **Upload audio files if needed** (mode 3 only)

   If audio files are local, upload each to HeyGen via `POST https://upload.heygen.com/v1/asset` to get a URL.

6. **Submit video generation for each slide**

   - Mode 1: `POST https://queue.fal.run/fal-ai/heygen/avatar4/digital-twin`
   - Mode 2: `POST https://api.heygen.com/v2/video/generate` with `voice.type: "text"`
   - Mode 3: `POST https://api.heygen.com/v2/video/generate` with `voice.type: "audio"` and `audio_url`

7. **Poll and download**

   - Mode 1: Poll fal.ai `status_url` every 15s, fetch result on `COMPLETED`.
   - Modes 2/3: Poll `GET https://api.heygen.com/v1/video_status.get?video_id=<id>` every 15s, download `video_url` on `completed`.
   - Time out after 10 minutes per video. Download as `slide-<NN>-<slug>.mp4`.

8. **Summarize** how many videos were downloaded, where they are, and any failures or timeouts.

**Guardrails**
- Never log the API key.
- Skip slides with empty narration text and no matching audio file.
- Download URLs expire, so download promptly after completion.
