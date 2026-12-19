---
name: heygen-narration
description: Generate narrated avatar videos for a slide deck using HeyGen via fal.ai. Creates one video per slide from a narration YAML, polls until complete, and downloads the results. Supports stock avatars, photo avatars, and custom audio lip-sync.
license: MIT
compatibility: Requires curl and a narration YAML file.
metadata:
  author: playspawn
  version: "3.0"
---

Generate narrated avatar videos for a slide deck using HeyGen. This skill creates one talking-avatar video per slide from a narration YAML file, polls for completion, and downloads the finished videos.

The skill supports two API backends depending on the use case:

- **fal.ai** (`fal_api_key`): For stock HeyGen avatars selected by name. Simpler, no HeyGen account needed.
- **Direct HeyGen API** (`heygen_api_key`): For custom avatar IDs (digital twins, photo avatars, or any avatar from your HeyGen account). Required when using `avatar_id` or custom audio lip-sync.

**Three modes of operation:**

1. **Stock avatar + TTS via fal.ai**: Pick a HeyGen avatar by name and a built-in voice. The narration text is spoken by HeyGen's TTS.
2. **Avatar by ID + TTS via HeyGen API**: Use any avatar by its ID (custom digital twin, photo avatar, or public avatar) with a HeyGen voice ID. The narration text is spoken by HeyGen's TTS.
3. **Avatar by ID + custom audio via HeyGen API**: Use any avatar by its ID with pre-generated audio files (e.g. from the ElevenLabs narration skill). The avatar lip-syncs to the provided audio.

Default to **mode 1** (fal.ai) unless the user provides an avatar ID or audio files.

**Secrets**

Check which secrets are available:
```bash
cat ~/.config/opencode/secrets/fal_api_key 2>/dev/null && echo "fal: OK" || echo "fal: MISSING"
cat ~/.config/opencode/secrets/heygen_api_key 2>/dev/null && echo "heygen: OK" || echo "heygen: MISSING"
```

- **Mode 1** requires `~/.config/opencode/secrets/fal_api_key`
- **Modes 2 and 3** require `~/.config/opencode/secrets/heygen_api_key`

If the needed key is missing, tell the user to create it:
```bash
echo -n "<your-key>" > ~/.config/opencode/secrets/<key_name> && chmod 600 ~/.config/opencode/secrets/<key_name>
```

**Input**

The user should provide:
1. A path to the narration YAML file (e.g., `presentation/narration.yaml`)
2. An output directory for the downloaded video files
3. One of:
   - An avatar name and voice name (mode 1)
   - An avatar ID and voice ID (mode 2)
   - An avatar ID and a directory of audio files (mode 3)

If the narration YAML path or output directory is missing, ask the user with the **AskUserQuestion tool**.

**Narration YAML format**

```yaml
slides:
  - number: 1
    title: Cover
    narration: >
      The text to be spoken for this slide.
  - number: 2
    title: Next Slide
    narration: >
      More text here.
```

**Steps**

1. **Determine mode and read the appropriate API key**

   Based on the user's input, determine which mode to use. Read the corresponding key.

2. **Read and parse the narration YAML**

   Read the narration YAML file. Extract the list of slides, each with `number`, `title`, and `narration`.

3. **Select avatar and voice configuration**

   If not already clear from the user's input, ask using the **AskUserQuestion tool**.

   - **Mode 1**: Avatar name (e.g., "Alex in Black Suit") and voice name (e.g., "Melissa"). Suggest "Alex in Black Suit" with "Melissa" if unsure.
   - **Mode 2**: Avatar ID and voice ID. The user can get these from `GET https://api.heygen.com/v2/avatars` and `GET https://api.heygen.com/v2/voices` using their API key.
   - **Mode 3**: Avatar ID and path to audio files directory. Audio files should follow the naming convention `slide-<NN>-<slug>.mp3` from the ElevenLabs skill. Match by zero-padded slide number prefix.

4. **Create the output directory**
   ```bash
   mkdir -p <output-directory>
   ```

5. **Submit video generation jobs for each slide**

   Use the **TodoWrite tool** to track progress through the slides.

   ---

   **Mode 1: Stock avatar via fal.ai**

   ```bash
   curl -s -X POST "https://queue.fal.run/fal-ai/heygen/avatar4/digital-twin" \
     -H "Authorization: Key <FAL_KEY>" \
     -H "Content-Type: application/json" \
     -d '{
       "character": {
         "avatar": "<avatar_name>",
         "avatar_style": "normal"
       },
       "voice": {
         "prompt": "<narration text>",
         "voice": "<voice_name>",
         "speed": 1
       },
       "resolution": "1080p"
     }'
   ```

   Response:
   ```json
   { "request_id": "...", "status_url": "...", "response_url": "..." }
   ```

   ---

   **Mode 2: Avatar by ID + TTS via HeyGen API**

   ```bash
   curl -s -X POST "https://api.heygen.com/v2/video/generate" \
     -H "X-Api-Key: <HEYGEN_KEY>" \
     -H "Content-Type: application/json" \
     -d '{
       "video_inputs": [{
         "character": {
           "type": "avatar",
           "avatar_id": "<avatar_id>",
           "avatar_style": "normal"
         },
         "voice": {
           "type": "text",
           "input_text": "<narration text>",
           "voice_id": "<voice_id>"
         }
       }],
       "dimension": {"width": 1920, "height": 1080},
       "title": "Slide <NN> - <title>"
     }'
   ```

   Response:
   ```json
   { "data": { "video_id": "..." } }
   ```

   ---

   **Mode 3: Avatar by ID + custom audio via HeyGen API**

   For each slide, match the corresponding audio file by slide number (e.g., `slide-03-*.mp3` for slide 3).

   The audio file must be accessible via URL. If the files are local, first upload them to HeyGen:
   ```bash
   curl -s -X POST "https://upload.heygen.com/v1/asset" \
     -H "X-Api-Key: <HEYGEN_KEY>" \
     -F "file=@<local-audio-file>"
   ```
   This returns `{ "data": { "url": "...", "asset_id": "..." } }`. Use the `url` as the `audio_url`.

   Then generate the video:
   ```bash
   curl -s -X POST "https://api.heygen.com/v2/video/generate" \
     -H "X-Api-Key: <HEYGEN_KEY>" \
     -H "Content-Type: application/json" \
     -d '{
       "video_inputs": [{
         "character": {
           "type": "avatar",
           "avatar_id": "<avatar_id>",
           "avatar_style": "normal"
         },
         "voice": {
           "type": "audio",
           "audio_url": "<audio_file_url>"
         }
       }],
       "dimension": {"width": 1920, "height": 1080},
       "title": "Slide <NN> - <title>"
     }'
   ```

   Response is the same as mode 2.

   ---

   If any request fails, log the error and continue with the remaining slides.

6. **Poll for completion and download**

   **For fal.ai (mode 1):**

   Poll the `status_url` returned by submit:
   ```bash
   curl -s "<status_url>" -H "Authorization: Key <FAL_KEY>"
   ```
   Status progression: `IN_QUEUE` -> `IN_PROGRESS` -> `COMPLETED`.

   When `COMPLETED`, fetch the result:
   ```bash
   curl -s "<response_url>" -H "Authorization: Key <FAL_KEY>"
   ```
   Result: `{ "video": { "url": "<video_url>" } }`.

   **For HeyGen API (modes 2 and 3):**

   Poll the status endpoint:
   ```bash
   curl -s "https://api.heygen.com/v1/video_status.get?video_id=<video_id>" \
     -H "X-Api-Key: <HEYGEN_KEY>"
   ```
   Status progression: `pending` -> `processing` -> `completed` or `failed`.

   When `completed`, the response includes `"video_url"`. Use that to download.

   **For all modes:**

   - Cycle through all pending requests rather than blocking on one.
   - Poll every 15 seconds.
   - Time out after 10 minutes per video.
   - Download as:
     ```bash
     curl -s -L "<video_url>" -o "<output-directory>/slide-<NN>-<slugified-title>.mp4"
     ```
   - Update the todo list as each video completes or fails.

7. **Report results**

   Summarize:
   - Number of videos downloaded successfully out of total slides
   - Output directory path
   - Any slides that failed or timed out, with the error or last known status
   - Total time taken

**Guardrails**

- Do not hardcode or log API keys in output. Read from secrets files and use only in curl headers.
- If the narration text for a slide is empty and no audio file is provided for it, skip that slide and note it in the summary.
- HeyGen videos can take several minutes to render. Be patient with polling and inform the user of progress.
- If the required API key file is missing, stop immediately with instructions.
- For mode 3, when matching audio files to slides, match by the zero-padded slide number at the start of the filename (e.g., `slide-03-*.mp3` matches slide 3). If an audio file is missing for a slide, skip that slide and note it.
- Download URLs from both fal.ai and HeyGen expire. Download promptly after completion.
