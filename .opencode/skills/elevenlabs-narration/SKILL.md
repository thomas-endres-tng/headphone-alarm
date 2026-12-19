---
name: elevenlabs-narration
description: Generate narrated audio files for a slide deck using ElevenLabs. Clones a voice from a sample, generates one audio file per slide from a narration YAML, and cleans up the cloned voice afterward.
license: MIT
compatibility: Requires curl and a narration YAML file.
metadata:
  author: playspawn
  version: "1.0"
---

Generate narrated audio files for a slide deck using the ElevenLabs API. This skill clones a voice from audio samples, generates one MP3 per slide from a narration YAML file, and deletes the cloned voice when done.

**Secrets**

- ElevenLabs API key is stored at `~/.config/opencode/secrets/elevenlabs_api_key`
- Read it once at the start: `cat ~/.config/opencode/secrets/elevenlabs_api_key`

**Input**

The user should provide:
1. A path to the narration YAML file (e.g., `presentation/narration.yaml`)
2. A path to one or more voice sample audio files for cloning (WAV or MP3, at least 30 seconds of clear speech)
3. An output directory for the generated audio files

If any of these are missing, ask the user with the **AskUserQuestion tool**.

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

1. **Read the API key**
   ```bash
   cat ~/.config/opencode/secrets/elevenlabs_api_key
   ```
   Store this value for all subsequent API calls as the `xi-api-key` header.

2. **Read and parse the narration YAML**

   Read the narration YAML file. Extract the list of slides, each with `number`, `title`, and `narration`.

3. **Clone the voice**

   Upload the voice sample file(s) to create an instant voice clone:
   ```bash
   curl -s -X POST "https://api.elevenlabs.io/v1/voices/add" \
     -H "xi-api-key: <API_KEY>" \
     -F "name=deck-narrator-temp" \
     -F "files=@<path-to-sample-file>" \
     -F "remove_background_noise=true"
   ```
   If multiple sample files are provided, add a `-F "files=@<path>"` for each one.

   The response JSON contains:
   ```json
   { "voice_id": "abc123..." }
   ```
   Store the `voice_id`. This is the voice used for all subsequent TTS calls and must be deleted at the end.

   If the request fails, show the error and stop.

4. **Create the output directory**
   ```bash
   mkdir -p <output-directory>
   ```

5. **Generate audio for each slide**

   Use the **TodoWrite tool** to track progress through the slides.

   For each slide in the narration YAML, in order:

   a. Make a TTS request:
      ```bash
      curl -s -X POST "https://api.elevenlabs.io/v1/text-to-speech/<voice_id>?output_format=mp3_44100_128" \
        -H "xi-api-key: <API_KEY>" \
        -H "Content-Type: application/json" \
        -d '{
          "text": "<narration text>",
          "model_id": "eleven_multilingual_v2",
          "voice_settings": {
            "stability": 0.6,
            "similarity_boost": 0.8,
            "style": 0.15,
            "use_speaker_boost": true
          }
        }' \
        -o "<output-directory>/slide-<number>-<slugified-title>.mp3"
      ```
      The filename uses the slide number zero-padded to two digits and a slugified version of the title (lowercase, hyphens, no special characters), e.g., `slide-01-cover.mp3`.

   b. Verify the output file exists and is not empty (not a JSON error response):
      ```bash
      file <output-path>
      ```
      If the output is a JSON error instead of audio, show the error, but continue with the remaining slides.

   c. Mark the slide as complete in the todo list.

6. **Clean up: delete the cloned voice**

   This step is mandatory, even if some TTS calls failed:
   ```bash
   curl -s -X DELETE "https://api.elevenlabs.io/v1/voices/<voice_id>" \
     -H "xi-api-key: <API_KEY>"
   ```
   Confirm the voice was deleted. If deletion fails, warn the user with the voice ID so they can delete it manually.

7. **Report results**

   Summarize:
   - Number of audio files generated successfully out of total slides
   - Output directory path
   - Any slides that failed, with the error
   - Confirmation that the cloned voice was deleted

**Guardrails**

- Always delete the cloned voice in step 6, even if earlier steps fail. Wrap the generation loop so that cleanup always runs.
- Do not leave orphaned cloned voices on the ElevenLabs account.
- Do not hardcode or log the API key in output. Read it from the secrets file and use it only in curl headers.
- If the narration text for a slide is empty, skip that slide and note it in the summary.
- If the voice clone creation fails, stop immediately since no audio can be generated without it.
