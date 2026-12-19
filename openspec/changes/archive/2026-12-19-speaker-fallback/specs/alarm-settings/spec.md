# Spec Delta

## MODIFIED Requirements

### Requirement: Fallback behaviour
The system SHALL let the user choose exactly one of "Vibrate Only" (default), "Play on Speaker" and "Do Nothing" for the case that no permitted headphones are connected when an alarm or timer rings.

#### Scenario: Change fallback
- **WHEN** the user selects "Do Nothing"
- **THEN** subsequent alarms without permitted headphones produce neither sound nor vibration

#### Scenario: Choose speaker
- **WHEN** the user selects "Play on Speaker"
- **THEN** subsequent alarms without permitted headphones play their tone on the current output (e.g. the iPhone speaker)

#### Scenario: Default
- **WHEN** the app is used for the first time
- **THEN** "Vibrate Only" is selected

### Requirement: Test sound
The system SHALL offer a "Play Test Sound" action that plays the default tone for 3 seconds on the output an alarm would use right now (permitted headphones, or the current output when "Play on Speaker" is chosen), and otherwise shows "No permitted headphones connected" without playing anything.

#### Scenario: Test without headphones
- **GIVEN** only the speaker is available and the fallback is "Vibrate Only"
- **WHEN** the user taps "Play Test Sound"
- **THEN** a message says no permitted headphones are connected and no sound is played

#### Scenario: Test on speaker
- **GIVEN** only the speaker is available and the fallback is "Play on Speaker"
- **WHEN** the user taps "Play Test Sound"
- **THEN** the default tone plays on the iPhone speaker for 3 seconds
