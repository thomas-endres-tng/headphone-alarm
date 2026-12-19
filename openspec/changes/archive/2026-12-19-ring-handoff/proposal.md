# Proposal

## Why

On-device test (iPhone 15 Pro, iOS 27.2.1, log of 2026-12-19 11:56): the app started the tone in
the AirPods, but ~1 s later the AlarmKit alarm alert **interrupted the app's audio session and
forced the route to the built-in speaker** for as long as it was on screen (even with a silent
sound). The app then believed the headphones were gone, applied "Do Nothing", and the system
alert vibrated anyway. Playing in headphones while the system alarm alert is showing is
impossible — design decision D1 of `headphone-alarm-clock` does not hold.

Also: the Timers "Cancel" button only reset the wheels; in the stock app it cancels the running
timer.

## What Changes

- **Hand-off:** when an alarm/timer fires and the app decides to play a tone, it immediately
  dismisses the system alert and rings itself: tone on the selected device, a Lock Screen
  notification with **Stop** and **Snooze**/**Repeat**, and its full-screen ringing view when the
  app is open.
- **Vibrate Only:** the real iOS alarm screen stays (it provides vibration and Stop/Snooze).
- **Do Nothing:** the system alert is dismissed immediately.
- If the app is not running, the iOS alert still appears as before (silent backup).
- Snoozing a handed-off alarm schedules a one-off system alarm for the snooze time; "Repeat" of
  a handed-off timer reschedules it with the system.
- Timers: grey **Cancel** cancels the most recently started active timer; disabled without one.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `alarm-ringing`: "System alarm presentation" (hand-off), plus new requirements for the
  ringing notification and snoozing handed-off alarms.
- `countdown-timer`: "Duration picker" (Cancel semantics).

## Impact

AlarmCore `RingMachine`/`RingController` (system-alert ownership), `RingSource` (snooze with
reschedule), `Alarm.pendingSnooze`, scheduler port (`scheduleSnooze`), new `RingNotifying` port;
app: UserNotifications adapter, AlarmKit one-off snooze alarms, Timers Cancel button.
Supersedes design D1 of `headphone-alarm-clock`.

## Out of Scope

- A full-screen Lock Screen UI for handed-off alarms (only iOS's own alarm UI is full-screen;
  third-party apps get notifications).
