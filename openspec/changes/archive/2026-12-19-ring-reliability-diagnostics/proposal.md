# Proposal

## Why

First on-device test (iPhone 15 Pro, iOS 27.2.1): connected AirPods never appeared in Settings
and an alarm with "Any Headphones" produced no sound. Root cause: the app only learned about
the audio route from `routeChangeNotification`s, which iOS does not reliably deliver while the
app's audio session is inactive — so the app kept assuming the iPhone speaker. In addition,
AlarmKit scheduling errors were stored but never shown, and there was no way to see on the
device *why* the app decided what it did.

## What Changes

- Ring decisions, previews, Settings and app activation always use the **live** audio route.
- Scheduling errors (other than "not authorized", which already has a banner) are shown as a
  banner on the Alarms screen.
- Debug builds get a **Diagnostics** section in Settings (raw route, AlarmKit permission, system
  alarm states, keep-alive state, last error) and log every ring decision and route change.
- `scripts/device.sh run` no longer attaches the console (detaching killed the app).

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `headphone-audio-routing`: adds "Live route evaluation".
- `alarm-management`: adds "Scheduling errors are visible".
- `alarm-ringing`: adds "Ringing survives audio interruptions" (found during on-device testing).

## Impact

AlarmCore (`RouteMonitor.refresh`, `RingController`, `AlarmListModel`, new `DiagnosticsModel`),
app (scene-phase refresh, banner, debug diagnostics, `os.Logger`), `scripts/device.sh`.

## Out of Scope

- Diagnostics in release builds; remote log upload.
