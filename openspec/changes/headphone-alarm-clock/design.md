# Design

## Context

Greenfield iOS app (see proposal.md – Why). Toolchain: Xcode 26, Swift 6 (strict concurrency),
iOS 26 deployment target, XcodeGen for the project file. The behaviour contract is in
`specs/`; implementation guardrails are in `AGENTS.md`.

Hard platform facts that shape everything:

1. **Only AlarmKit (iOS 26+) can present a real alarm** (lock-screen full-screen alert, breaks
   through Silent/Focus, Stop/Snooze). Its sound is played by the *system*, on the speaker, and
   the app cannot choose the route. → AlarmKit must be given a **silent** sound.
2. **An app can only play its own audio if its process is alive.** A suspended app does not get
   CPU time at alarm time. → The app keeps an `AVAudioSession` (`.playback`, `.mixWithOthers`)
   active with a silent loop while any alarm is enabled (`UIBackgroundModes: audio`). This is
   the approach used by Sleep Cycle, Alarmy etc.
3. **The output route cannot be forced to a specific Bluetooth device** by public API. iOS
   decides the route (last connected device wins). → "Select headphones" means *permit-list*:
   the alarm plays only if the current route *is* a permitted headphone.
4. **When headphones disconnect, iOS reroutes playing audio to the speaker.** → We must stop
   playback on `routeChangeNotification` (`.oldDeviceUnavailable`) and use `AVPlayer`, which
   additionally auto-pauses on that event.
5. **Core Haptics does not run in the background**; `AudioServicesPlayAlertSound(kSystemSoundID_Vibrate)`
   does while an audio session is active. → Vibration loop uses AudioToolbox.
6. **Apple's ringtones are not available to third-party apps.** → Bundle original tones.

## Goals / Non-Goals

**Goals:**
- Pixel/behaviour parity with Clock › Alarms for list, editor and ringing presentation.
- Zero audible speaker output, provably enforced by one pure, unit-tested policy function.
- All decision logic in a platform-free Swift package testable with `swift test` in seconds.

**Non-Goals:**
- Working headphone audio after the user force-quits the app (impossible; AlarmKit alert
  still appears, silently — documented in the manual and shown as an in-app hint).
- Supporting iOS < 26.

## Decisions

### D1 – Hybrid: AlarmKit for presentation & timing, in-process engine for audio

> **Superseded in part by `ring-handoff`:** on-device testing showed the AlarmKit alert owns the
> audio session while visible (interrupts the app, forces the speaker). The app now releases the
> alert and rings itself whenever it plays a tone.

AlarmKit schedules each enabled alarm (`.relative(time, repeats: .weekly/.never)`,
`secondaryButtonBehavior: .countdown`, `postAlert = snooze`) with `sound: .named("silence.caf")`.
The app observes `AlarmManager.alarmUpdates`; when an alarm enters `.alerting` the in-process
`RingController` decides the outcome and plays/vibrates. Stop/Snooze buttons run
`LiveActivityIntent`s in the app process (`AlarmManager.stop/countdown`) and the resulting
state change stops audio.
*Alternatives:* (a) local notifications + background audio only – no full-screen alarm, no
Silent-mode breakthrough, not "exactly like iOS". (b) AlarmKit only – rings on the speaker,
violating the core requirement.

### D2 – Safety-net timer
`alarmUpdates` delivery to a background app is not documented. A `DueAlarmWatcher` additionally
fires at each enabled alarm's next occurrence (computed by `NextOccurrence`). Both paths emit
`RingEvent.alarmDue(id)`; the reducer is idempotent per alarm id, so double delivery is harmless.

### D3 – Pure reducer for ringing (`RingMachine`)
`reduce(state, event, environment) -> (state, [RingEffect])` in AlarmCore.
Events: `alarmDue`, `routeChanged`, `stop`, `snooze`, `systemAlarmEnded`, `tick`.
Effects: `playTone`, `stopTone`, `startVibration`, `stopVibration`, `dismissSystemAlarm`,
`disableOneShotAlarm`. The `RingOutcomePolicy` (pure function of sound, route, settings) is the
single place deciding speaker-safety. *Alternative:* imperative controller with flags – hard to
test the many route/stop/snooze interleavings.

### D4 – Route classification by port type + stable UID
`AudioOutput(uid, name, kind)` mapped from `AVAudioSessionPortDescription`. `kind ∈ {wired,
bluetoothA2DP, bluetoothLE, bluetoothHFP, usb, speaker, receiver, airPlay, carPlay, hdmi, other}`;
`isHeadphone` is true only for the first five. Permit-list matches on `uid` (the Bluetooth MAC-
derived UID is stable for a device). Wired headphones share a generic UID – acceptable.

### D5 – Layering (see AGENTS.md)
```
HeadphoneAlarm (app)         SwiftUI views, composition root, adapters (AlarmKit, AVFoundation,
                             AudioToolbox, file/UserDefaults persistence), App Intents
HeadphoneAlarmWidget (ext)   Live Activity UI for AlarmAttributes (snooze countdown)
Shared/                      AlarmMetadata + LiveActivityIntents (compiled into app + widget)
Packages/AlarmCore           Domain + use cases + @Observable feature models + port protocols
```
Dependencies point inward only: app → AlarmCore; AlarmCore imports Foundation + Observation only.
AlarmCore is a SwiftPM package (for fast `swift test`); the Xcode project compiles the same
sources as a framework target so app builds never depend on SwiftPM resolution.

### D6 – Persistence
Alarms: JSON file in Application Support (`alarms.json`, atomic writes). Settings + known
headphones: JSON in `UserDefaults`. Both behind repository protocols with in-memory fakes.

### D7 – Tones
Original tones generated once (ElevenLabs sound-effects skill), converted to 44.1 kHz
`.caf`, ≤ 30 s, loopable, checked into `HeadphoneAlarm/Resources/Tones`. `silence.caf` is
generated with `afconvert`.

### D8 – UI-test mode
Launch argument `-ui-testing` makes the composition root inject in-memory repositories, a fake
scheduler and a fake audio route, so UI tests and manual screenshots need no permissions.

## Risks / Trade-offs

- [User force-quits app → silent alarm] → in-app hint, manual section, AlarmKit alert still
  shows and (system-controlled) may vibrate.
- [App Review may reject silent keep-alive audio] → personal-use app; documented.
- [AlarmKit vibrates on its own even in "Do nothing"] → on `alarmDue` with `.silent` outcome
  we immediately call `AlarmManager.stop`, which ends the system alert.
- [Few ms of speaker audio on headphone unplug] → `AVPlayer` auto-pause + synchronous stop on
  route-change notification; volume ramp starts at 0 for first 200 ms.
- [Battery drain from keep-alive] → session only active while ≥ 1 alarm is enabled; silent
  buffer, no network.
- [Bluetooth speakers look like headphones (A2DP)] → default "Any Headphones" is a trade-off;
  the manual recommends selecting specific devices.

## Migration Plan

Not applicable (new app). Rollback = uninstall.
