# Proposal

## Why

The stock iOS Clock alarm always rings through the built-in speaker (even when headphones are
connected it plays on both), which wakes up partners, roommates or a sleeping baby. People who
sleep with earbuds or a sleep headband want an alarm that behaves *exactly* like the iOS alarm
they already know, but is audible only to them. iOS 26 introduced AlarmKit, which for the first
time lets third-party apps present real system alarms (lock-screen alert, Dynamic Island, Stop /
Snooze, breaks through Silent mode and Focus), making a faithful clone feasible now.

## What Changes

- New iOS 26 app **"Headphone Alarm"** that reproduces the stock Clock app's *Alarms* tab:
  alarm list, add/edit sheet (time wheel, Repeat, Label, Sound, Snooze), enable toggles,
  swipe-to-delete, Edit mode, repeat summaries ("Weekdays", "Every day", …), one-time alarms
  that switch themselves off after ringing, Stop / Snooze from the lock screen.
- Alarm audio is played **only through headphones**. The built-in speaker is never used for
  audible alarm sound — not at ring time, not when headphones disconnect while ringing.
- New **Settings** screen:
  - *Alarm headphones*: choose which remembered headphones may play the alarm
    (or "Any headphones").
  - *When no headphones are connected*: **Vibrate only** or **Do nothing**.
- Bundled, original alarm tones (the system's own ringtones cannot be used by third-party apps).
- A Slidev user manual (`docs/manual`) and implementation guardrails (`AGENTS.md`).

## Capabilities

### New Capabilities
- `alarm-management`: creating, editing, deleting, enabling/disabling and listing alarms, including
  repeat rules, labels, sound choice and snooze, mirroring the stock iOS Clock Alarms tab.
- `alarm-ringing`: what happens when an alarm fires — presentation, Stop, Snooze, one-time alarm
  deactivation, and the decision whether to play sound, vibrate or stay silent.
- `headphone-audio-routing`: guarantees that alarm audio only reaches selected headphones,
  remembers headphone devices, and reacts to headphones connecting/disconnecting.
- `alarm-settings`: user preferences for allowed headphones and the no-headphones fallback.

### Modified Capabilities
- (none — greenfield project)

## Impact

- New Xcode project generated with XcodeGen (`project.yml`): app target, widget extension
  (AlarmKit Live Activity), local Swift package `AlarmCore` (pure domain logic + tests).
- Frameworks: SwiftUI, AlarmKit, ActivityKit, AppIntents, AVFoundation, AudioToolbox.
- Entitlements / Info.plist: `NSAlarmKitUsageDescription`, `UIBackgroundModes = audio`.

## Out of Scope

- World Clock tab of the Clock app. (Stopwatch and Timers: added by change `clock-tabs-stopwatch-timer`.)
- The *Sleep | Wake Up* section (requires HealthKit Sleep Schedule, not available to third parties).
- Apple's built-in ringtones, "Pick a song" from Apple Music, and Tone Store.
- Custom vibration pattern editor (iOS does not expose custom vibration patterns to apps).
- Forcing iOS to switch the active audio route to a particular Bluetooth device (not possible via
  public API — see design.md).
- Apple Watch companion, iPad layout optimisation, widgets other than the AlarmKit Live Activity.
