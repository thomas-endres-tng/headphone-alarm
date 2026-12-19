# Design

## Context

iOS offers no public API to set the system/output volume. Apps can *read*
`AVAudioSession.outputVolume` and scale their own player. The user explicitly wants full-volume
alarms even with a low sleeping volume, and accepted the unofficial `MPVolumeView` workaround.

## Goals / Non-Goals

**Goals:** absolute alarm loudness in all cases; the user's volume is restored afterwards.
**Non-Goals:** changing the volume for previews (they only boost).

## Decisions

### D1 – Pure volume plan
`AlarmVolume.plan(target:deviceVolume:)` → `VolumePlan(systemVolume:gain:)`:
device ≥ target → no system change, `gain = target / device` (≤ 1);
device < target → `systemVolume = target`, `gain = 1`. If setting the system volume fails:
`boostGain = min(4, target / device)`. Table-tested in AlarmCore. The reducer is unchanged;
`RingController` applies the plan when it performs `.playTone`, restores the system volume when the
occurrence ends (state no longer ringing), never on intermediate route flips. Previews use
`boostGain` only (no system change).

### D1b – Unofficial system volume (documented exception to AGENTS.md rule 5)
`SystemVolumeControlling` adapter: an off-screen `MPVolumeView` installed in the key window at
launch; its internal `UISlider` is set to the target. Isolated in one file, logged, and the core
treats failure (no slider, no window) as "not possible" → digital boost. Risk: may break in a
future iOS; App Review risk (personal app).

### D1c – AVAudioEngine tone player
`AVPlayer.volume` is capped at 1. The tone player becomes `AVAudioEngine` + `AVAudioPlayerNode`
(looping PCM buffer) + `AVAudioUnitEQ.globalGain` for gain > 1 (≤ +12 dB) and the main mixer's
`outputVolume` for gain ≤ 1. Route-change/interruption rules stay as before.

### D2 – Ports
`DeviceVolumeReading.outputVolume` (adapter: `AVAudioSession.sharedInstance().outputVolume`).
`TonePlaying.play(_:on:loop:duration:volume:)`; the player fades in to `volume` and keeps it across
interruption resumes and media-service resets.

### D3 – Settings
`AlarmSettings.alarmVolume` (clamped 0.05…1, decoded with default 1.0 for older data).
`SettingsModel` exposes percent text and `previewVolume()` (2 s default tone) called when the
slider is released; the footer explains the raise-and-restore behaviour.

## Risks / Trade-offs

- [`outputVolume` may be stale while our session is inactive] → the keep-alive keeps the session
  active whenever an alarm/timer is pending; previews activate it first.
