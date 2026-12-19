# Design

## Context

See proposal.md. Settings currently hold `HeadphoneSelection` (`.any` | `.specific(uids)`), a
three-way fallback incl. `.playOnSpeaker`, and `knownHeadphones`. `RingOutcomePolicy` is the only
decision point; the tone player only plays on exactly the decided single output (kept as is).

## Goals / Non-Goals

**Goals:** one permit-list for every output kind; lossless migration; single decision point.
**Non-Goals:** choosing among several connected devices (iOS owns the active route).

## Decisions

### D1 – `DeviceSelection { anyHeadphones: Bool, devices: Set<String> }`
Replaces the enum so "Any Headphones" can be combined with non-headphone devices.
Rules (pure, tested): ticking a headphone turns *Any* off; ticking *Any* removes specific
headphones (keeps others); an empty selection becomes *Any*.
*Alternative:* keep the enum and add a separate "extra devices" set — two concepts for one list.

### D2 – Selection identity
`AudioOutput.selectionID` = port UID, except the built-in speaker which uses the constant
`"builtInSpeaker"` (its UID is not documented as stable). The iPhone Speaker row is synthetic and
always shown; the speaker and receiver are never stored as remembered devices.

### D3 – Permission rule
`permittedOutput(in route)`: a single-output route → that output if permitted; multi-output →
only if all outputs are headphones (old rule) and one is permitted. Fallback: `.vibrate` / `.silent`.

### D4 – Migration
`AlarmSettings` gets a custom `Decodable` init that reads the new format and the legacy one
(`selection: {"any":{}} | {"specific":{"_0":[…]}}`, `knownHeadphones`, fallback
`"playOnSpeaker"` → `.vibrateOnly` + `builtInSpeaker` ticked).

### D5 – Guardrail
AGENTS.md non-negotiable 1: "no sound on any output that is not permitted by the device
selection"; speaker-safety tests assert this for every output kind and both selection states.

## Risks / Trade-offs

- [Bluetooth speakers and headphones are both A2DP] → "Any Headphones" still covers A2DP speakers;
  documented; users can untick *Any* and tick exact devices.
- [Ticked device connected but not active] → fallback; manual explains Control Center switching.
