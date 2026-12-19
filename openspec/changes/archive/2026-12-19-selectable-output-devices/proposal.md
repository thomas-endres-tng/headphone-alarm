# Proposal

## Why

Users want to choose freely *which* devices may ring — e.g. "my AirPods **or** the bedroom
Bluetooth speaker" — instead of "headphones only, plus a blunt 'Play on Speaker' fallback that
uses whatever is connected". A single device list with any number of ticked devices is simpler
to understand and more precise.

## What Changes

- *Settings › Alarm Headphones* becomes **Alarm Devices**: "Any Headphones" plus every remembered
  output device of any kind (headphones, Bluetooth speakers, AirPlay, CarPlay, …) and an always
  present **iPhone Speaker** row. Any number can be ticked.
- When an alarm/timer rings it plays on the **currently active output if that device is ticked**
  (or is headphones while "Any Headphones" is ticked); otherwise the fallback applies.
- **BREAKING:** the "Play on Speaker" fallback is removed; fallbacks are again *Vibrate Only* and
  *Do Nothing*. Stored settings using "Play on Speaker" migrate to *Vibrate Only* + "iPhone
  Speaker" ticked.
- Guardrail: "never play on an output the user has not ticked".

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `alarm-settings`: device list replaces headphone list; fallback back to two options; test sound.
- `headphone-audio-routing`: classification/permission rules for any device; remembering all
  devices; route-change behaviour.
- `alarm-ringing`: ring outcome decision uses ticked devices.
- `alarm-management`: sound preview follows ticked devices.
- `countdown-timer`: timer sound follows the same rules.

## Impact

AlarmCore settings model (+ migration), policy, settings model/UI, tests, AGENTS.md, manual.

## Out of Scope

- Switching iOS to a ticked device that is connected but not the active output (no public API);
  in that case the fallback applies. Users can switch output in Control Center.
- Per-alarm device choice.
