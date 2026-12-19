# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: Timer sound is headphones only`
- TO: `### Requirement: Timer sound follows the alarm audio rules`

## MODIFIED Requirements

### Requirement: Timer sound follows the alarm audio rules
A finished timer SHALL use exactly the same ring outcome rules as alarms: tone on permitted headphones, otherwise the "No Headphones Connected" setting (Vibrate Only / Play on Speaker / Do Nothing); non-headphone or unselected outputs are used only with "Play on Speaker"; a route change while ringing stops the tone and re-applies the rules; auto-stop after 15 minutes.

#### Scenario: Timer ends without headphones
- **GIVEN** no permitted headphones are connected and the fallback is "Vibrate Only"
- **WHEN** a timer ends
- **THEN** the phone vibrates and no sound is played through the speaker

#### Scenario: Timer ends with Do Nothing
- **GIVEN** no permitted headphones are connected and the fallback is "Do Nothing"
- **WHEN** a timer ends
- **THEN** no sound or vibration is produced and the timer is removed

#### Scenario: Timer ends on speaker
- **GIVEN** only the iPhone speaker is available and the fallback is "Play on Speaker"
- **WHEN** a timer with sound "Pulse" ends
- **THEN** "Pulse" plays on the iPhone speaker
