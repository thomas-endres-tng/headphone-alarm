# Spec Delta

## MODIFIED Requirements

### Requirement: Sound selection
The system SHALL show a "Sound" list of bundled tones with a checkmark on the selected one and a "None" option, and SHALL preview the tone when tapped — only on the active output if it is a ticked device.

#### Scenario: Preview without headphones
- **GIVEN** the active output is not a ticked device
- **WHEN** the user taps a tone in the Sound list
- **THEN** the tone is selected but no preview sound is played

#### Scenario: Preview on speaker
- **GIVEN** the active output is the iPhone speaker and "iPhone Speaker" is ticked
- **WHEN** the user taps a tone in the Sound list
- **THEN** the tone is previewed on the iPhone speaker
