# Spec Delta

## MODIFIED Requirements

### Requirement: Ring outcome decision
When an alarm becomes due the system SHALL decide the outcome once, from the alarm's sound and the current audio route: permitted headphones connected and a sound selected → play sound on headphones; otherwise apply the no-headphones fallback (Vibrate Only, Play on Speaker or Do Nothing).

#### Scenario: Headphones connected
- **GIVEN** permitted headphones are the current output and the alarm sound is "Beacon"
- **WHEN** the alarm becomes due
- **THEN** "Beacon" plays in a loop through the headphones

#### Scenario: No headphones, vibrate only
- **GIVEN** no permitted headphones are connected and the fallback is "Vibrate only"
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no sound is played through the speaker

#### Scenario: No headphones, play on speaker
- **GIVEN** the current output is the iPhone speaker and the fallback is "Play on Speaker"
- **WHEN** the alarm with sound "Beacon" becomes due
- **THEN** "Beacon" plays in a loop on the iPhone speaker

#### Scenario: Play on speaker while another device is routed
- **GIVEN** the fallback is "Play on Speaker" and the current output is an unselected Bluetooth speaker
- **WHEN** the alarm with sound "Beacon" becomes due
- **THEN** "Beacon" plays on the Bluetooth speaker

#### Scenario: Play on speaker with several outputs
- **GIVEN** the fallback is "Play on Speaker" and the current route has more than one output
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates and no tone is played

#### Scenario: No headphones, do nothing
- **GIVEN** no permitted headphones are connected and the fallback is "Do nothing"
- **WHEN** the alarm becomes due
- **THEN** no sound and no vibration is produced and the alarm is dismissed automatically

#### Scenario: Sound "None"
- **GIVEN** the alarm sound is "None" and headphones are connected
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no tone is played
