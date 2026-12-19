---
description: Generate narrated audio files for a slide deck using ElevenLabs voice cloning
---

Generate narrated MP3 audio files for each slide in a presentation using ElevenLabs. Clones a voice from sample audio, generates one file per slide, and deletes the cloned voice afterward.

**Input**: The argument after `/narrate-elevenlabs` can include the narration YAML path, voice sample path, and output directory. Any missing values will be asked for.

**Steps**

1. **Parse input and fill gaps**

   Extract from the user's input:
   - Narration YAML path (e.g., `presentation/narration.yaml`)
   - Voice sample path(s) (WAV or MP3, at least 30 seconds of clear speech)
   - Output directory

   If any are missing, ask with the **AskUserQuestion tool**.

2. **Read the API key**
   ```bash
   cat ~/.config/opencode/secrets/elevenlabs_api_key
   ```

3. **Read the narration YAML and validate it has slides with narration text.**

4. **Clone the voice**
   ```bash
   curl -s -X POST "https://api.elevenlabs.io/v1/voices/add" \
     -H "xi-api-key: <API_KEY>" \
     -F "name=deck-narrator-temp" \
     -F "files=@<sample-path>" \
     -F "remove_background_noise=true"
   ```
   Store the returned `voice_id`.

5. **Generate audio for each slide**

   For each slide, call the TTS endpoint and save as `slide-<NN>-<slug>.mp3` in the output directory:
   ```bash
   curl -s -X POST "https://api.elevenlabs.io/v1/text-to-speech/<voice_id>?output_format=mp3_44100_128" \
     -H "xi-api-key: <API_KEY>" \
     -H "Content-Type: application/json" \
     -d '{"text": "<narration>", "model_id": "eleven_multilingual_v2", "voice_settings": {"stability": 0.6, "similarity_boost": 0.8, "style": 0.15, "use_speaker_boost": true}}' \
     -o "<output-dir>/slide-<NN>-<slug>.mp3"
   ```
   Verify each file is valid audio, not a JSON error response.

6. **Delete the cloned voice** (always, even if generation had failures)
   ```bash
   curl -s -X DELETE "https://api.elevenlabs.io/v1/voices/<voice_id>" \
     -H "xi-api-key: <API_KEY>"
   ```

7. **Summarize** how many files were generated, where they are, and any failures.

**Guardrails**
- Always clean up the cloned voice, even on failure.
- Never log the API key.
- Skip slides with empty narration text.
