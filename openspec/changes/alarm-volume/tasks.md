# Tasks

## 1. Core

- [x] 1.1 `AlarmVolume.gain`, `AlarmSettings.alarmVolume` (+ legacy decoding); verify table and migration tests
- [x] 1.2 `DeviceVolumeReading` port, `TonePlaying.play(volume:)`, controller + previewer apply the gain; verify controller/preview tests
- [x] 1.3 `SettingsModel` volume (percent, hint, preview, persistence); verify tests

## 2. App

- [x] 2.1 Output-volume adapter, player fade-in to target volume (kept on resume/reset); verify build
- [x] 2.2 Settings "Alarm Volume" section with slider, hint, preview on release; verify build + screenshot
- [x] 2.3 Manual; verify `npm run build`, `openspec validate --strict`

## 2b. Louder than the device volume (user request)

- [x] 2.4 `AlarmVolume.plan` + `boostGain`, `SystemVolumeControlling` port, controller raise/restore, previews boost; remove low-volume hint; verify tests
- [x] 2.5 MPVolumeView adapter (exception documented in AGENTS.md), AVAudioEngine tone player with gain > 1; verify build

## 3. Verification

- [ ] 3.1 iPhoneTwo: alarm at 30 % with high AirPods volume is quieter; alarm at 100 % with 15 % AirPods volume is loud and 15 % is restored after Stop (locked phone); verify by ear + `pull-log`
