# Tasks

## 1. Core

- [x] 1.1 Reducer: `hasSystemAlert`, `systemAlertActive`, `releaseSystemAlert`, notification effects, `alarmSnoozed(needsReschedule:)`; verify RingMachine tests for every alarm-ringing scenario incl. log replay of 2026-12-19
- [x] 1.2 `Alarm.pendingSnooze`, `scheduleSnooze` port, AlarmStore snooze/finish/disable/delete/reconcile/watcher; verify tests
- [x] 1.3 TimerStore Repeat reschedules after hand-off; `TimersModel.cancelLatest`/`canCancel`; verify tests
- [x] 1.4 `RingNotifying` port, controller wiring (show/hide/actions); verify controller tests with fake notifier

## 2. App

- [x] 2.1 AlarmKit: `scheduleSnooze` (`.fixed`), log release/stop; verify build
- [x] 2.2 UserNotifications adapter + authorization + delegate; verify build
- [x] 2.3 Timers Cancel button; verify UI test update compiles
- [x] 2.4 Manual + AGENTS.md (hand-off rule); verify `npm run build`, `openspec validate --strict`

## 3. Verification

- [x] 3.1 iPhoneTwo: alarm + timer play in AirPods for > 1 min with phone locked; Do Nothing silent; Vibrate Only shows iOS alarm; notification Stop/Snooze/Repeat; verify with `pull-log` *(alarm plays in AirPods after hand-off — confirmed by user 2026-12-19)*
