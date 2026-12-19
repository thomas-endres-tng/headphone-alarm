# Design

## Context

See proposal.md. Today `RingOutcomePolicy` is the single place that may produce `.playTone`, and
only for permitted headphone-only routes; `HeadphoneTonePlayer` additionally refuses any
non-headphone route and stops on `.oldDeviceUnavailable`.

## Goals / Non-Goals

**Goals:** speaker playback only as an explicit, user-chosen fallback; keep a single decision point
and keep the adapter's "defence in depth".
**Non-Goals:** routing to arbitrary non-headphone devices; separate alarm/timer fallbacks.

## Decisions

### D1 – New fallback case, same outcome type
`NoHeadphonesFallback.playOnSpeaker`. Permitted headphones always win. Otherwise, with
`.playOnSpeaker`, the policy returns `.playTone(tone, on: output)` for the live route's output if
the route has **exactly one** output (built-in speaker, Bluetooth speaker, AirPlay, unselected
headphones, CarPlay …). Empty or multi-output routes → `.vibrate`. (Decided with the user: play on
whatever is connected rather than vibrating when it is not the built-in speaker.)
Sound "None" → `.vibrate`, as with headphones. No new effect types: the reducer's existing
outcome transitions (`stopTone` → `playTone`) already move playback between outputs.
*Alternatives:* (a) built-in speaker only, vibrate otherwise — first iteration, replaced at the
user's request. (b) `overrideOutputAudioPort(.speaker)` to force the built-in speaker — requires
`.playAndRecord` (microphone indicator, mic permission). Rejected.

### D2 – Adapter guard: "play only on exactly the decided output"
`HeadphoneTonePlayer` (responsibility widened, file name kept) plays only if the live route is
exactly `[output]` — the output the policy decided, nothing else. On *every* route
change it stops synchronously if the live route no longer equals the output it is playing on
(superset of the old `.oldDeviceUnavailable` rule). The reducer then re-applies the policy.

### D3 – Previews share the policy
`RingOutcomePolicy.previewOutput` returns the permitted headphone, or with `.playOnSpeaker` the
single live output. Settings "Right Now" then shows e.g. "iPhone Speaker" or "JBL Flip".

### D4 – Guardrail wording
AGENTS.md non-negotiable 1 becomes: never use a non-headphone output **except** when the user chose
*Play on Speaker* (then only the single live output); tests must cover both directions.

## Risks / Trade-offs

- [Speaker volume follows media volume, not ringer volume] → documented in manual.
- [Brief silence when moving from headphones to speaker] → required by the immediate-stop rule;
  acceptable.
