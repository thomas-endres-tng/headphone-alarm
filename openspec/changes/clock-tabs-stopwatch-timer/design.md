# Design

## Context

Builds on `headphone-alarm-clock` (see its design.md for AlarmKit + in-process audio, D1–D8).
Motivation: proposal.md. Constraints added by this change:

- AlarmKit also schedules **timers** (`AlarmConfiguration.timer` / `countdownDuration.preAlert`)
  with pause/resume, Live Activity countdown and an alert with a secondary button — exactly the
  stock timer behaviour. Same platform limits apply (system sound only on speaker → silent sound).
- Only one `AVAudioSession` keep-alive exists; it must stay active while *any* alarm is enabled
  **or** any timer is running.
- The ring pipeline (`RingMachine`, `RingController`) currently knows only alarms.

## Goals / Non-Goals

**Goals:** stock-identical Stopwatch and Timers; zero duplication of speaker-safety logic —
timers go through the very same `RingOutcomePolicy`/`RingMachine`.

**Non-Goals:** World Clock; "Stop Playing" timer end action.

## Decisions

### D1 – Ring sources instead of alarm-only lookup
`RingController` receives `[RingSource]` (implemented by `AlarmStore` and `TimerStore`). A source
answers `ringInfo(id)` (kind, label, sound, has secondary action) and is told `finished(id)` and
`snoozed(id)`. For timers "snooze" *is* "Repeat" (AlarmKit `countdown(id:)` restarts
`postAlert = duration`), so the reducer stays generic. `RingEffect.alarmSnoozed(id)` is added so
`TimerStore` can restart its own countdown state.
*Alternative:* separate TimerRingController — would duplicate the safety-critical state machine.

### D2 – Duplicate-due handling becomes time-window based
Timers end at arbitrary seconds, so minute-truncated occurrences no longer deduplicate AlarmKit vs.
safety-net watcher. New rule: a due event for an id that is *currently ringing* is ignored; after
it ended, a due within `RingingConstants.duplicateWindow` (60 s) of the handled one is ignored;
a snooze/repeat clears the handled marker so short repeats still ring.

### D3 – Keep-alive coordination
`KeepAliveCoordinator` (core, `@Observable`) aggregates demands (`"alarms"`, `"timers"`) and drives
the single `KeepAliveControlling` port; it also owns the health flag used by the warning banner.

### D4 – Stopwatch is pure date arithmetic
`StopwatchState` stores `startedAt` + `accumulated` + completed `laps`; elapsed = accumulated +
(now − startedAt). No timers run while not visible; the view refreshes via `TimelineView(.animation)`.
Persisted on every change through the new `KeyValueStoring` port → survives termination for free.

### D5 – Timer state
`CountdownTimer.state` is `.running(endDate)` or `.paused(remaining)`. Timers are scheduled in
AlarmKit with `preAlert = remaining`, `postAlert = duration` (for Repeat). On launch, running
timers whose end date passed and that the system no longer knows are dropped. AlarmStore's
reconciliation ignores ids owned by timers (otherwise it would cancel them as stale).

### D6 – Navigation
`NavigationModel` (core) persists the selected `AppTab` through `KeyValueStoring`.
The root view is a `TabView`; the ringing full-screen cover moves from the alarm list to the root.

### D7 – Generic key-value port
`KeyValueStoring` (`data(forKey:)`, `set(_:forKey:)`) with a UserDefaults adapter and an in-memory
fake; stopwatch, timers and navigation use it via a small Codable helper.

## Risks / Trade-offs

- [AlarmKit limit on scheduled alarms+timers] → surfaced as `limitReached` error state.
- [Very short Repeat timers (<60 s) vs duplicate window] → handled by clearing the marker on
  snooze/repeat (D2), covered by tests.
- [Stopwatch display cost] → `TimelineView(.animation)` only while the tab is visible.
