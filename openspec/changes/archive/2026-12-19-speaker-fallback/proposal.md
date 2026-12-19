# Proposal

## Why

Some users would rather be woken by the iPhone speaker than miss an alarm when their headphones
are not connected (battery empty, earbuds fell out, forgot to pair). Today the only fallbacks are
"Vibrate Only" and "Do Nothing".

## What Changes

- New third option **"Play on Speaker"** in *Settings › No Headphones Connected*
  (default stays "Vibrate Only").
- With that option, an alarm or timer that finds no permitted headphones plays its tone on
  **whatever device is the current output** — the built-in iPhone speaker, a Bluetooth speaker,
  AirPlay, or headphones that are not ticked in Settings.
- If the output changes while ringing, the tone stops immediately and continues on the new output
  (permitted headphones always take precedence).
- Previews and *Play Test Sound* follow the same rule.
- **BREAKING (guardrail):** the rule "non-headphone outputs are never used" becomes "non-headphone
  outputs are used only when the user explicitly chose *Play on Speaker*". AGENTS.md is updated.

## Capabilities

### New Capabilities
- (none)

### Modified Capabilities
- `alarm-settings`: fallback gains "Play on Speaker"; test sound may use the speaker.
- `alarm-ringing`: ring outcome decision includes the speaker fallback.
- `headphone-audio-routing`: "never the speaker" becomes "no *unintended* speaker output";
  rerouting while ringing.
- `alarm-management`: sound preview may use the speaker when chosen.
- `countdown-timer`: timer sound follows the same rules incl. speaker fallback.

## Impact

AlarmCore (`NoHeadphonesFallback`, `RingOutcomePolicy`, previews), the tone player adapter's route
guard, Settings UI, manual, AGENTS.md, tests.

## Out of Scope

- Forcing the *built-in* speaker while another device is routed (would require the microphone
  audio category and its recording indicator).
- Routes with several simultaneous outputs: the alarm vibrates instead.
- Separate fallback choices for alarms vs. timers.
