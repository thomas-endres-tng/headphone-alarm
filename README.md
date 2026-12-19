# Headphone Alarm

A 1:1 clone of the iOS Clock app — **Alarms, Stopwatch and Timers** tabs — whose alarms and timers
ring **only on the output devices you tick** — by default any headphones; add e.g. a Bluetooth
speaker or the iPhone Speaker as you like. If the active output isn't ticked it vibrates or does
nothing — your choice in Settings (default: vibrate).

- Spec (OpenSpec): main specs in `openspec/specs/`; changes in `openspec/changes/`
  (`headphone-alarm-clock`, `clock-tabs-stopwatch-timer`, `selectable-output-devices`;
  archived: `speaker-fallback`)
- Implementation guardrails: `AGENTS.md`
- User manual (Slidev): `docs/manual`

## Requirements

Xcode 26+, iOS 26+ device (AlarmKit), [XcodeGen](https://github.com/yonaskolb/XcodeGen).

## Build & run

```sh
xcodegen generate
open HeadphoneAlarm.xcodeproj    # set your Development Team, run on an iPhone
```

## Tests

```sh
Packages/AlarmCore/test.sh       # 123 unit tests: domain, ringing, stopwatch, timers, view models
xcodebuild test -project HeadphoneAlarm.xcodeproj -scheme HeadphoneAlarm \
  -destination 'platform=iOS Simulator,name=iPhone 17'   # UI tests (-ui-testing mode)
```

In restricted/sandboxed shells use `scripts/sandbox-build.sh build|test` (no asset catalog,
compiler sandbox disabled).

## User manual

```sh
cd docs/manual && npm install
npm run dev      # present
npm run build    # static site in dist/
```

## Project layout

| Path | Contents |
|---|---|
| `Packages/AlarmCore` | Platform-free core: domain (alarms, stopwatch, timers), `RingMachine`, ports, `@Observable` models + tests |
| `HeadphoneAlarm/` | SwiftUI app, composition root, adapters (AlarmKit, AVFoundation, persistence) |
| `HeadphoneAlarmWidget/` | Live Activity for timer / snooze countdowns |
| `Shared/` | AlarmKit metadata + Stop/Snooze App Intents (app + widget) |
| `HeadphoneAlarmUITests/` | XCUITest flows |

## Known platform limits

- The app must stay in the App Switcher; if force-quit, alarms and timers still appear on the Lock
  Screen but silently (iOS only lets running apps play audio).
- World Clock tab and the timer option "Stop Playing" are not implemented.
- iOS decides which connected device is active; the ticked devices act as a permit-list
  (a ticked device that is connected but not active is not used).
- Apple's ringtones are unavailable to third-party apps — six original tones are bundled.
- Needs on-device verification for background ringing with real headphones (see AGENTS.md §3).
