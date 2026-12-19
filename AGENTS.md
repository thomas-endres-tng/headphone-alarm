# AGENTS.md — Implementation Guardrails

Headphone Alarm: a 1:1 clone of the iOS Clock app (Alarms, Stopwatch, Timers tabs) whose alarms
and timers ring **only on output devices the user ticked** (default: any headphones).
The behaviour contract lives in `openspec/` (read `openspec/changes/*/specs` or `openspec/specs`
first). This file defines *how* code is written. When a rule here conflicts with convenience,
the rule wins; when it conflicts with the spec, update the spec first (OpenSpec workflow).

## 0. Non-negotiables

1. **Never make an audible sound on an output that is not permitted by the device selection**
   (`DeviceSelection`: ticked devices, plus any headphone while "Any Headphones" is ticked). Only
   the active output is ever used; multi-output routes only if all outputs are headphones.
   Speaker-safety tests must cover every output kind, ticked and unticked.
   Every code path that starts audio (alarms, timers, previews) MUST go through `RingOutcomePolicy` /
   `AlarmSettings.permittedOutput`. New ringing things implement `RingSource`
   and reuse `RingMachine` — never a second ring pipeline. No `AVAudioPlayer.play()` in a view. No "temporary" debug beeps.
2. AlarmKit alarms and timers are always scheduled with the bundled **silent** sound (`silence.caf`).
   While the iOS alarm alert is on screen it owns audio (interrupts us, forces the speaker), so
   before the app plays a tone it MUST **hand off**: remove the AlarmKit alarm
   (`releaseSystemAlert` → `AlarmManager.stop`) and ring itself with the Lock Screen notification.
   Never keep an AlarmKit alarm alerting/counting down/paused while playing: iOS holds the audio
   for all of these (device logs 2026-12-19). Only *Vibrate Only* keeps the iOS alert.
3. On any route change away from the output being played on (e.g. `.oldDeviceUnavailable`),
   audio stops synchronously before anything else; the ring controller then re-applies the policy.
4. Parity with the stock Clock app: wording, defaults (label "Alarm", snooze on / 9 min, Repeat
   "Never"), layout and gestures. Deviations need a spec change.
5. Public API only. No private frameworks, no KVC on Apple types.
   **Single documented exception** (user decision, alarm-volume D1b): `SystemVolumeWorkaround`
   sets the device volume via an off-screen `MPVolumeView` slider so alarms can be louder than a
   low sleeping volume. It lives only in that file, must log, must report failure (core then boosts
   digitally ≤ 4×), and the original volume is restored when the occurrence ends. No other code
   may touch `MPVolumeView`.

## 1. Architecture

```
HeadphoneAlarm/            iOS app target – UI + adapters + composition root
  App/                     @main, RootView (tab bar), CompositionRoot (only place that instantiates adapters)
  Features/<Feature>/      SwiftUI views; no business logic (AlarmList, AlarmEditor, Stopwatch,
                           Timers, Settings, Ringing, Shared)
  Infrastructure/          Adapters implementing AlarmCore ports (AlarmKit, AVFoundation,
                           AudioToolbox, persistence)
  Resources/               Assets, tones
HeadphoneAlarmWidget/      Widget extension (AlarmKit Live Activity: timer/snooze countdowns) – presentation only
Shared/                    Code compiled into app AND widget (AlarmMetadata, LiveActivityIntents)
Packages/AlarmCore/        Platform-free core: Domain, Ringing, Ports, Features (@Observable models).
                           SwiftPM package for `swift test`; the Xcode project compiles the same
                           sources as the `AlarmCore` framework target (no SwiftPM resolution).
HeadphoneAlarmUITests/     XCUITest smoke flows (run with -ui-testing)
```

Rules:
- **Dependency direction is inward.** App → AlarmCore. AlarmCore imports only `Foundation`
  and `Observation`. Never `SwiftUI`, `UIKit`, `AVFoundation`, `AlarmKit` inside AlarmCore.
- **Ports & adapters.** Anything touching the OS (time, files, audio, alarms, haptics) is a
  protocol in `AlarmCore/Ports` with a production adapter in `Infrastructure/` and a fake in
  the test target (`AlarmCoreTests/Fakes`).
- **Pure decisions, thin effects.** Ringing logic is a reducer (`RingMachine`) returning
  effects; `RingController` only executes them. New ringing behaviour = new event/effect + test.
- **Views are dumb.** Views read state from an `@Observable` model and call intent methods
  (`model.toggle(id)`). No persistence, scheduling or formatting logic in views.
- **Single composition root.** `CompositionRoot` wires everything; `-ui-testing` swaps in fakes.
  No singletons other than Apple's (`AlarmManager.shared`, `AVAudioSession.sharedInstance()`),
  and those are touched only inside adapters.
- **Concurrency.** Swift 6 strict concurrency, no `@unchecked Sendable` without a comment
  explaining the invariant. UI models are `@MainActor`. No `DispatchQueue.main.asyncAfter` for
  logic; inject a `Clock`/`now` instead.
- **System callbacks.** Implement Apple delegate methods with completion handlers and call the
  completion on the main thread; never use the `async` delegate variants from `nonisolated`
  code (UNUserNotificationCenter `async` didReceive crashed the app on every notification tap).
- **Time.** Never call `Date()` in core logic; inject `now: () -> Date` and `Calendar`.
  Stopwatch and timers are stored as dates/remaining time, never as ticking counters.
- **Keep-alive.** Only `KeepAliveCoordinator` talks to `KeepAliveControlling`; stores declare a demand.

## 2. Clean code

- Swift API Design Guidelines naming; types are nouns, methods are verbs, Booleans read as
  assertions (`isEnabled`, `isHeadphone`).
- Functions ≤ ~30 lines, types ≤ ~250 lines; split by responsibility, not by line count alone.
- Prefer value types (`struct`, `enum`) for models; enums with associated values over flags.
- No force unwraps / `try!` / `fatalError` outside tests and the composition root's truly
  impossible cases.
- No magic numbers: snooze default, auto-stop (15 min), vibration interval live in one
  `RingingConstants`/`Alarm.Defaults` type.
- User-facing strings are written exactly as in the stock Clock app and kept in one place per
  feature (`Strings` enum) so wording parity is reviewable.
- Errors are typed (`enum …Error: Error`), surfaced to the UI as state, never swallowed
  silently (`try?` only with a comment why ignoring is safe).
- Comments explain *why* (platform quirks, Apple bugs), not *what*.
- No dead code, no commented-out code, no TODO without a linked task in `tasks.md`.

## 3. Testing

- **Test-first for AlarmCore.** Every domain rule and every spec scenario that is decidable
  without the OS has a test in `Packages/AlarmCore/Tests` (Swift Testing: `@Test`, `#expect`).
  Name tests after the scenario: `@Test("No headphones, vibrate only")`.
- **Run:** `Packages/AlarmCore/test.sh` (wraps `swift test`) — must pass before every commit; < 10 s.
- **Speaker-safety tests are mandatory**: any change to routing/ringing adds a test asserting
  that no `playTone` effect is emitted for non-headphone outputs.
- **Table-driven** tests for policies (sound × route × selection × fallback).
- **Deterministic:** fixed `TimeZone`, `Locale`, `Calendar` and injected `now` in every date
  test; include a DST transition case.
- **Fakes over mocks:** hand-written fakes recording calls; no mocking frameworks.
- **UI tests** (`HeadphoneAlarmUITests`) cover add → edit → toggle → delete and Settings,
  launched with `-ui-testing`. Run:
  `xcodebuild test -project HeadphoneAlarm.xcodeproj -scheme HeadphoneAlarm -destination 'platform=iOS Simulator,name=iPhone 17'`
  In sandboxed agent shells use `scripts/sandbox-build.sh build|test` (XCUITest cannot reach
  `testmanagerd` there — UI tests then run on the host only).
- **Screenshots for the manual:** launch with
  `-ui-testing -demo-data [-no-headphones] [-tick-speaker] [-tab alarms|stopwatch|timers] [-screen editor|settings|ringing|timer-ringing]`
  and capture with `xcrun simctl io booted screenshot docs/manual/public/screens/<name>.png`.
- **Device diagnostics:** `scripts/device.sh pull-log` (event log incl. audio health checks),
  `scripts/device.sh crashes` (crash reports → `build/crashes/`); debug launch argument
  `-selftest-audio` plays through the real audio pipeline and logs each step (simulator too).
- **Manual device checklist** (cannot be automated: real AlarmKit + Bluetooth): locked-phone
  ring with AirPods, unplug while ringing (no speaker sound; with *iPhone Speaker* ticked: continues
  on the speaker), ticked vs. unticked Bluetooth speaker (plays / stays silent), ringing notification
  Stop/Snooze/Repeat (locked: no restart at unlock), alarm volume 30 % with high device volume (quieter), alarm volume 100 % with 15 % device volume
  (loud, 15 % restored after Stop/Snooze, phone locked), alarm still ringing in AirPods after > 1 min, snooze, Do-nothing mode, timer end
  with Repeat, timer pause/resume from the app while locked, stopwatch after app termination.

## 4. Workflow

1. Spec first: change behaviour → update `openspec/changes/<change>/specs`, run
   `npx @fission-ai/openspec validate <change> --strict`.
2. Implement tasks from `tasks.md` in order; tick the box only when its verification passed.
3. Regenerate the Xcode project after touching `project.yml`: `xcodegen generate`.
   Never edit `HeadphoneAlarm.xcodeproj` by hand.
4. Keep the user manual (`docs/manual/slides.md`) in sync with user-visible changes.
