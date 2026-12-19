# Tasks

## 1. Core refactoring

- [x] 1.1 `KeyValueStoring` port + in-memory fake; verify Codable helper round-trip test
- [x] 1.2 `KeepAliveCoordinator` replacing direct keep-alive use in `AlarmStore`; verify tests that a running timer alone keeps the session alive
- [x] 1.3 `RingSource` + `RingRequest.kind`, `alarmSnoozed` effect, duplicate window (D2); verify updated RingMachine tests incl. "already ringing same id is ignored" and short Repeat
- [x] 1.4 Generalise `DueAlarmWatcher` to multiple due sources; verify next-due test with alarms + timers

## 2. Navigation

- [x] 2.1 `AppTab` + `NavigationModel` persisted via `KeyValueStoring`; verify first-launch and relaunch tests
- [x] 2.2 Root `TabView` (Alarms, Stopwatch, Timers) with ringing cover at root; verify simulator screenshot

## 3. Stopwatch

- [x] 3.1 `StopwatchState` (start/stop/lap/reset, elapsed, current lap, fastest/slowest) + formatter; verify tests for every stopwatch scenario
- [x] 3.2 `StopwatchModel` with persistence; verify relaunch-while-running test
- [x] 3.3 Stopwatch view: digital/analog pages, round buttons, lap list colours; verify simulator screenshot

## 4. Timers

- [x] 4.1 `CountdownTimer`, `RecentTimer`, duration text/remaining formatting; verify tests
- [x] 4.2 `TimerStore` (start, pause, resume, cancel, finish, repeat, recents, reconcile) as `RingSource` + due source; verify tests with fake scheduler
- [x] 4.3 `TimersModel` (wheels, Start enabled, label default, preview through headphones only); verify tests
- [x] 4.4 AlarmKit timer scheduling (pause/resume/cancel), widget countdown title; verify build
- [x] 4.5 Timers view: wheels, Label, When Timer Ends, active timers with progress ring, Recents; verify simulator screenshot
- [x] 4.6 Ringing view shows "Repeat" for timers; verify ringing screenshot for a timer

## 5. Docs & tests

- [ ] 5.1 UI tests for tab switching, stopwatch and timers; verify they compile (run on host) *(compile ✓; execution blocked in sandbox — run on host)*
- [x] 5.2 Update Slidev manual (start screen, Stopwatch, Timers, settings wording); verify `npm run build`
- [x] 5.3 Update README/AGENTS.md where structure changed; verify `openspec validate --strict` for both changes

## Workflow follow-up

- Run UI tests and on-device checks on the host (sandbox blocks testmanagerd).
