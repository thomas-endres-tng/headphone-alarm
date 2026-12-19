# Spec Delta

## REMOVED Requirements

### Requirement: Ring outcome decision
**Reason**: Decided per selected device now; the "Play on Speaker" fallback no longer exists.
**Migration**: See "Ring outcome by selected device".

## ADDED Requirements

### Requirement: Ring outcome by selected device
When an alarm becomes due the system SHALL decide the outcome from the alarm's sound and the active output: active output is a permitted device and a sound is selected → play the sound on it; otherwise apply the fallback (Vibrate Only or Do Nothing).

#### Scenario: Headphones connected
- **GIVEN** permitted headphones are the current output and the alarm sound is "Beacon"
- **WHEN** the alarm becomes due
- **THEN** "Beacon" plays in a loop through the headphones

#### Scenario: Ticked iPhone speaker
- **GIVEN** the active output is the iPhone speaker and "iPhone Speaker" is ticked
- **WHEN** the alarm with sound "Beacon" becomes due
- **THEN** "Beacon" plays in a loop on the iPhone speaker

#### Scenario: No selected device, vibrate only
- **GIVEN** the active output is not a ticked device and the fallback is "Vibrate only"
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no sound is played

#### Scenario: No selected device, do nothing
- **GIVEN** the active output is not a ticked device and the fallback is "Do nothing"
- **WHEN** the alarm becomes due
- **THEN** no sound and no vibration is produced and the alarm is dismissed automatically

#### Scenario: Sound "None"
- **GIVEN** the alarm sound is "None" and a ticked device is active
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no tone is played
