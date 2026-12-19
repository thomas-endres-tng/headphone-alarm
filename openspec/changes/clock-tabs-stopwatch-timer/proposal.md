# Proposal

## Why

The app opens straight into an alarm list, while the stock Clock app opens into a tab bar and
also offers a Stopwatch and Timers. To be "exactly like the iOS Clock" the start screen and these
two tools must behave like the stock app — and a timer that goes off at night has the same
problem as an alarm, so it must also be audible only through headphones.

## What Changes

- The start screen becomes a tab bar with **Alarms**, **Stopwatch** and **Timers**; the app
  reopens on the tab that was used last (first launch: Alarms).
- New **Stopwatch** tab: digital and analog face (swipe between them), Start/Stop, Lap/Reset,
  lap list with fastest (green) and slowest (red) lap; keeps running in the background and
  across app restarts.
- New **Timers** tab: hour/minute/second wheels, Label, *When Timer Ends* sound, several
  timers at once, pause/resume/cancel, Recents list; Live Activity countdown; when a timer
  ends it shows the system alert with **Stop** and **Repeat**.
- Timer sound follows the **same headphone-only rules** as alarms (permitted headphones,
  *Vibrate Only* / *Do Nothing* fallback, never the speaker).
- Settings wording now covers alarms *and* timers.
- User manual updated with the new tabs.

## Capabilities

### New Capabilities
- `app-navigation`: the tab-bar start screen and restoring the last-used tab.
- `stopwatch`: measuring elapsed time with laps, like the stock Stopwatch.
- `countdown-timer`: setting, running, pausing and ending countdown timers, including how a
  finished timer rings (headphones only).

### Modified Capabilities
- (none — `alarm-management`, `alarm-ringing`, `headphone-audio-routing` and `alarm-settings`
  are still in the unarchived change `headphone-alarm-clock`; this change only adds behaviour
  and reuses their rules by reference.)

## Impact

- AlarmCore: new domain types (stopwatch, countdown timer), stores/models, a key-value port,
  shared keep-alive coordination, generalised ring sources (alarms + timers).
- App: `TabView` root, two new feature folders, AlarmKit timer scheduling, widget shows timer
  countdowns.
- Supersedes the "Stopwatch and Timers tabs" item in `headphone-alarm-clock`'s Out of Scope.

## Out of Scope

- World Clock tab (decided with the user).
- *When Timer Ends › Stop Playing* (stopping other apps' media) — needs deliberately
  interrupting other apps' audio sessions; deferred.
- Stopwatch/Timer Lock Screen widgets other than the AlarmKit Live Activity.
