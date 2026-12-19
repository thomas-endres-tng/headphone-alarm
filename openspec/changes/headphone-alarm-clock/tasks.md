# Tasks

## 1. Scaffolding

- [x] 1.1 Write `AGENTS.md` with architecture, clean-code and testing guardrails; verify the file exists and is referenced from `openspec/config.yaml`
- [x] 1.2 Create `Packages/AlarmCore` Swift package (library + test target, Swift Testing); verify `swift test` runs green with a placeholder test
- [x] 1.3 Create `project.yml` (app, widget extension, UI-test target, Info.plist keys `NSAlarmKitUsageDescription`, `UIBackgroundModes=audio`); verify `xcodegen generate` and a simulator build succeed

## 2. Domain (AlarmCore)

- [x] 2.1 `Alarm`, `Weekday`, `AlarmTime`, `AlarmSound`, `Snooze` models (Codable); verify encode/decode round-trip tests pass
- [x] 2.2 `RepeatSummary` formatter (Never / Every day / Weekdays / Weekends / Every X / short names, list-subtitle casing); verify tests for every spec scenario
- [x] 2.3 `NextOccurrence` calculator (time zone + locale aware); verify tests for passed-today, weekly repeat, DST day
- [x] 2.4 `AudioOutput`, `OutputKind`, `HeadphoneSelection`, `NoHeadphonesFallback`, `AlarmSettings`; verify classification tests (speaker/AirPlay are never headphones)
- [x] 2.5 `RingOutcomePolicy` (sound vs vibrate vs silent); verify a table-driven test covering all combinations
- [x] 2.6 `RingMachine` reducer (due, route change, stop, snooze, auto-stop after 15 min, idempotency); verify tests for each `alarm-ringing` and routing scenario

## 3. Use cases & feature models (AlarmCore)

- [x] 3.1 Port protocols (`AlarmRepository`, `SettingsRepository`, `AlarmScheduling`, `AudioRouteProviding`, `TonePlaying`, `Vibrating`, `KeepAlive`) and in-memory fakes; verify fakes compile in tests
- [x] 3.2 `AlarmListModel` (sorting, toggle, delete, permission state, keep-alive warning); verify tests that toggling schedules/cancels via fake scheduler
- [x] 3.3 `AlarmEditorModel` (defaults, label fallback, save enables alarm, delete); verify tests
- [x] 3.4 `SettingsModel` (Any vs specific selection rules, forget device, fallback, test sound gating); verify tests
- [x] 3.5 `RingController` (executes `RingMachine` effects through ports, remembers headphones on route change); verify tests with fakes that no tone is played when route is speaker

## 4. iOS adapters & app

- [ ] 4.1 Persistence adapters (JSON file, UserDefaults); verify by relaunching the simulator app and seeing alarms persist *(pending: host run without `-ui-testing`)*
- [ ] 4.2 AVFoundation adapters: route provider, `AVPlayer` tone player with route-change stop, silent keep-alive, AudioToolbox vibrator; verify build and manual check on device *(build ✓; device check pending)*
- [x] 4.3 AlarmKit adapter + `Shared/` metadata and Stop/Snooze `LiveActivityIntent`s, `alarmUpdates` observer, safety-net watcher; verify build
- [x] 4.4 Widget extension with Live Activity for snooze countdown; verify build
- [x] 4.5 SwiftUI screens: Alarms list, Add/Edit sheet (wheel, Repeat, Label, Sound, Snooze), Settings; verify visually in simulator against the stock Clock app
- [x] 4.6 Generate original tones + `silence.caf` and add to bundle; verify files play in Sound picker preview
- [ ] 4.7 Composition root with `-ui-testing` mode; verify UI test add/edit/delete passes on simulator *(composition ✓ via simctl screenshots; XCUITest must run on host — sandbox blocks testmanagerd)*

## 5. Documentation

- [x] 5.1 Slidev user manual in `docs/manual` with simulator screenshots; verify `npx slidev build` succeeds
- [x] 5.2 README with build/run/test instructions; verify commands run as written

## 6. Integration

- [ ] 6.1 Run `swift test`, simulator build and UI tests together; verify all green and `openspec validate --strict` passes *(unit tests + build + validate ✓; UI tests pending on host)*

## Workflow follow-up

- On-device verification of background ringing with real headphones (requires physical iPhone).
- Archive the change after review.
