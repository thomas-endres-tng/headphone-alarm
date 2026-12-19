# Tasks

## 1. Core

- [x] 1.1 `RouteMonitor.refresh()`; used by `RingController.handle`, `TonePreviewer`, `SettingsModel.refresh()`; verify test "stale route without notification still plays on headphones" and "Settings shows unseen AirPods"
- [x] 1.2 `AlarmListModel.schedulingErrorMessage` from alarm and timer stores; verify tests for show and recovery
- [x] 1.3 `DiagnosticsModel` and `RingController.onDecision` hook; verify tests

## 2. App

- [x] 2.1 Scene-phase refresh, Settings `onAppear` refresh, scheduling error banner; verify build
- [x] 2.2 DEBUG Diagnostics section + `os.Logger` in composition root and adapters; verify build and screenshot
- [x] 2.3 `scripts/device.sh`: `run` without console, new `console` command; verify `sh -n`

- [x] 2.4 Tone player resumes after interruption end / media-services reset (only on the same, still exact route); verify build
- [x] 2.5 Persistent event log (`Library/Logs/events.log`, capped) + "Recent events" in debug Diagnostics + `scripts/device.sh pull-log`; verify build and `sh -n`

## 3. Verification

- [x] 3.1 Re-run on iPhoneTwo: AirPods listed, alarm plays in AirPods; verify with diagnostics + logs *(AirPods listed ✓; playback fixed by ring-handoff ✓ 2026-12-19)*
