# Tasks

## 1. Core

- [x] 1.1 Add `NoHeadphonesFallback.playOnSpeaker` ("Play on Speaker") and policy rule incl. preview output; verify table-driven policy tests (speaker route, BT speaker route, sound None)
- [x] 1.2 Update speaker-safety tests: no tone on any non-headphone output unless fallback is speaker *and* output is the built-in speaker; verify suite passes
- [x] 1.3 Ringing transitions headphones ↔ speaker; verify RingMachine + controller tests for unplug/reconnect with speaker fallback, and timer on speaker

## 1b. Revision: play on whatever is connected

- [x] 1.4 Policy: with Play on Speaker use the single current output of any kind; empty/multi-output routes vibrate; verify updated table, speaker-safety and RingMachine tests

## 2. App

- [x] 2.1 Tone player guard: play only on exactly the decided output; stop on any route change that diverges; verify build
- [x] 2.3 Remove the built-in-speaker-only restriction from the tone player guard; update Settings/editor footers; verify build and screenshot
- [x] 2.2 Settings: third option with icon, footer wording, "iPhone Speaker" in Right Now; verify screenshot

## 3. Docs

- [x] 3.1 AGENTS.md non-negotiable 1 reworded (D4); verify text
- [x] 3.2 Manual: settings + ringing tables + good-to-know; verify `npm run build`
- [x] 3.4 Update AGENTS.md, manual and README for "whatever is connected"; verify `npm run build` and `openspec validate --strict`
- [x] 3.3 `openspec validate speaker-fallback --strict`; verify passes
