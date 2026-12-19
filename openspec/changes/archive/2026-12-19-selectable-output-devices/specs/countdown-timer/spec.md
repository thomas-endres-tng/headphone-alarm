# Spec Delta

## MODIFIED Requirements

### Requirement: Timer sound follows the alarm audio rules
A finished timer SHALL use exactly the same ring outcome rules as alarms: tone on the active output if it is a permitted device, otherwise the fallback (Vibrate Only / Do Nothing); unselected outputs are never used; a route change while ringing stops the tone and re-applies the rules; auto-stop after 15 minutes.

#### Scenario: Timer ends without headphones
- **GIVEN** the active output is not a ticked device and the fallback is "Vibrate Only"
- **WHEN** a timer ends
- **THEN** the phone vibrates and no sound is played

#### Scenario: Timer ends with Do Nothing
- **GIVEN** the active output is not a ticked device and the fallback is "Do Nothing"
- **WHEN** a timer ends
- **THEN** no sound or vibration is produced and the timer is removed

#### Scenario: Timer ends on speaker
- **GIVEN** "JBL Flip" is ticked and the active output
- **WHEN** a timer with sound "Pulse" ends
- **THEN** "Pulse" plays on "JBL Flip"

### Requirement: Label and sound
The system SHALL offer a "Label" text field and a "When Timer Ends" list with the bundled tones and "None"; tapping a tone previews it only on the active output if it is a ticked device.

#### Scenario: Label defaults to duration
- **WHEN** a 5-minute timer is started without a label
- **THEN** its row shows "5 min" as its label
