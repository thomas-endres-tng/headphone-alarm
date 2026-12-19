# Tasks

## 1. Core

- [x] 1.1 `DeviceSelection`, `KnownDevice`, `AudioOutput.selectionID`, selection rules; verify unit tests for every alarm-settings selection scenario
- [x] 1.2 Legacy decoding/migration incl. "playOnSpeaker"; verify migration tests with legacy JSON
- [x] 1.3 Remove `.playOnSpeaker`; policy uses `permittedOutput`; verify policy table + speaker-safety tests for all output kinds
- [x] 1.4 Settings model rows (synthetic iPhone Speaker, connected badge, forget rules, test sound message); verify tests

## 2. App

- [x] 2.1 Settings UI "Alarm Devices" with kind icons, two fallbacks, footers; verify build + screenshot
- [x] 2.2 UI-testing demo data includes a Bluetooth speaker; launch arg `-speaker-fallback` replaced by `-tick-speaker`; UI test updated; verify test build

## 3. Docs

- [x] 3.1 AGENTS.md, README, manual updated; verify `npm run build` and `openspec validate --all --strict`
