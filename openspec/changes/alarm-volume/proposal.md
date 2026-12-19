# Proposal

## Why

The alarm currently plays at whatever media volume the headphones happen to be set to — e.g.
very loud after music, or barely audible after a podcast at night. The stock Clock app has a
separate alarm volume (Ringtone & Alerts); users want the same: one alarm volume that does not
depend on the current volume.

## What Changes

- New **Alarm Volume** slider in Settings (5–100 %, default 100 %) for all alarms and timers.
- When ringing (and for previews/test sound) the app scales its own playback so the alarm sounds
  at the chosen fraction of full volume: gain = alarm volume ÷ current device volume, at most 1.
- If the current device volume is below the alarm volume (e.g. low for falling asleep), the app
  **raises the system volume** to the alarm volume when the alarm starts and **restores** the
  previous volume when it ends — via an unofficial `MPVolumeView` workaround (user decision,
  documented exception to AGENTS.md rule 5). If that fails, it boosts its own tone digitally
  (up to 4×).
- Releasing the slider plays a short preview at the new volume (through permitted devices only).

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `alarm-settings`: adds "Alarm volume".
- `alarm-ringing`: adds "Ringing volume".

## Impact

AlarmCore: `AlarmSettings.alarmVolume` (+ decoding default), `AlarmVolume.plan`, ports
`DeviceVolumeReading` and `SystemVolumeControlling`, `TonePlaying.play(volume:)` with gain > 1,
`RingController`, `TonePreviewer`, `SettingsModel`; app: output-volume reader, MPVolumeView
adapter, AVAudioEngine tone player (gain/boost), Settings slider; AGENTS.md exception; manual.

## Out of Scope

- Per-alarm volumes.
