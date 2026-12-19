# Design

## Context

See proposal.md. `RouteMonitor` cached the route at init and updated it only from
notifications; `RingController`, `TonePreviewer` and `SettingsModel` read that cache.

## Goals / Non-Goals

**Goals:** decisions never use a stale route; failures are visible on the device.
**Non-Goals:** release-build diagnostics, analytics.

## Decisions

### D1 – Pull, don't only push
`RouteMonitor.refresh()` re-reads `AudioRouteProviding.currentRoute`, publishes it and notifies
listeners if it changed (which also remembers new devices). Called by `RingController.handle`
before every reduction, by `TonePreviewer` before previews, by Settings on appear and by the app
on `scenePhase == .active`. Notifications remain as a fast path.
*Alternative:* polling timer — wastes energy, still racy.

### D2 – Diagnostics model in core, view only in DEBUG
`DiagnosticsModel` exposes plain strings (route outputs with kind/UID, permission, system alarm
states, keep-alive health, last errors, current ring state). The Settings section is compiled only
with `#if DEBUG`, so release behaviour is unchanged.

### D3 – Logging via an observer hook
`RingController.onDecision` (`(RingEvent, AudioRoute, [RingEffect]) -> Void`) lets the composition
root log with `os.Logger` (subsystem `com.endrest.headphonealarm`); core stays free of `os`.
Adapters log route changes, keep-alive activation and AlarmKit errors directly.

## Risks / Trade-offs

- [Reading the route on every event costs an IPC call] → events are rare (seconds apart).
