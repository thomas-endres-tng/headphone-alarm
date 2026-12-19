# Design

## Context

Evidence (device log 2026-12-19): `alarmDue → playing on AirPods` at 11:56:00.04, then
`keep-alive interruption began` + `route → builtInSpeaker` at 11:56:01, back to AirPods only after
the system alert was stopped at 11:56:13. The AlarmKit alert owns audio while visible.

## Goals / Non-Goals

**Goals:** headphone audio actually plays; Do Nothing is really silent; Vibrate Only keeps the
genuine iOS alarm screen; AlarmKit remains the timing source and the backup when the app is dead.
**Non-Goals:** full-screen custom Lock Screen UI (not possible for third-party apps).

## Decisions

### D1 – System-alert ownership in the reducer
`RingRequest.hasSystemAlert` (true when the due event comes from AlarmKit `alerting`) and
`Ringing.systemAlertActive`. On due:
- `.silent` → `stopSystemAlarm` + finished (unchanged).
- `.vibrate` with a system alert → keep it (`systemAlertActive = true`); no own vibration.
- otherwise → `releaseSystemAlert` (AlarmManager.stop) + own output + `showRingingNotification`.
Re-evaluation while the system alert is active only acts if the outcome becomes `.playTone`
(then hand-off). A due for an id that is already ringing hands off a late system alert (watcher
fired first) or adopts it when the outcome is `.vibrate`.
The `systemStopped` echo of our own release is ignored while ringing without a system alert.
*Alternative:* `countdown(id:)` to silence the alert — shows a misleading "Snoozing" activity.

### D2 – Snooze/Repeat after hand-off
`RingEffect.alarmSnoozed(id, needsReschedule:)`. Via the system alert (`snoozeSystemAlarm`) AlarmKit
re-alerts itself (`needsReschedule: false`). After hand-off (`true`): `AlarmStore` schedules a
one-off AlarmKit alarm (`.fixed(date)`) under a new id stored as `Alarm.pendingSnooze {id, fireDate}`;
`ringInfo/finished/snoozed` resolve that id to the alarm; reconciliation treats it as owned;
disable/delete cancel it; the watcher includes it. `TimerStore` restarts and reschedules the timer.

### D3 – Ringing notification port
`RingNotifying` (core port): `show(id:title:secondaryAction:)`, `hide()`, `observe(action handler)`,
`requestAuthorization()`. Adapter: `UNUserNotificationCenter`, categories `ring.alarm`
(Stop, Snooze) / `ring.alarm.nosnooze` (Stop) / `ring.timer` (Stop, Repeat), no sound,
interruption level time-sensitive (falls back to active without the entitlement). Actions route to
`RingController.stop()/snooze()` if the id matches the ringing one.

### D4 – Transient route flip during hand-off
Dismissing the alert briefly interrupts our session and flips the route to the speaker; the tone
player resumes after the interruption (ring-reliability-diagnostics) and the reducer re-plays once
the route returns. A short own vibration may occur in between; accepted.

## Risks / Trade-offs

- [Lock Screen shows a notification instead of the full-screen alarm when playing in headphones]
  → required by iOS; documented in the manual.
- [Notification permission denied] → ringing still works; only the Lock Screen buttons are missing;
  in-app view and Control Center/AirPods still work. Diagnostics show the permission.
