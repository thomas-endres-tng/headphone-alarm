# Spec Delta

## MODIFIED Requirements

### Requirement: Sound selection
The system SHALL show a "Sound" list of bundled tones with a checkmark on the selected one and a "None" option, and SHALL preview the tone when tapped — through permitted headphones, or on the current output only if the fallback is "Play on Speaker".

#### Scenario: Preview without headphones
- **GIVEN** no permitted headphones are connected and the fallback is not "Play on Speaker"
- **WHEN** the user taps a tone in the Sound list
- **THEN** the tone is selected but no preview sound is played through the speaker

#### Scenario: Preview on speaker
- **GIVEN** only the iPhone speaker is available and the fallback is "Play on Speaker"
- **WHEN** the user taps a tone in the Sound list
- **THEN** the tone is previewed on the iPhone speaker
