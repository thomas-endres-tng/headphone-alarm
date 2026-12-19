# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: Never fall back to the speaker`
- TO: `### Requirement: No unintended speaker output`

## MODIFIED Requirements

### Requirement: No unintended speaker output
The system SHALL stop alarm audio immediately (within 100 ms of the route change notification) whenever the live output differs from the output the ring decision chose, and SHALL then re-apply the ring decision. Non-headphone outputs and unselected headphones SHALL only ever be used when the fallback is "Play on Speaker", and then only the single current output.

#### Scenario: Headphones removed while ringing
- **GIVEN** an alarm is playing through headphones and the fallback is "Vibrate only"
- **WHEN** the headphones are disconnected
- **THEN** sound stops, nothing is heard from the speaker, and the phone starts vibrating

#### Scenario: Headphones removed while ringing, speaker fallback
- **GIVEN** an alarm is playing through headphones and the fallback is "Play on Speaker"
- **WHEN** the headphones are disconnected
- **THEN** the tone stops in the headphones and continues on the new current output (e.g. the iPhone speaker)

#### Scenario: Headphones reconnected while ringing
- **GIVEN** an alarm is vibrating or playing on the speaker because no headphones were connected
- **WHEN** permitted headphones connect before the alarm is stopped
- **THEN** the alarm sound plays through the headphones only

#### Scenario: Bluetooth speaker connects while playing on the iPhone speaker
- **GIVEN** an alarm is playing on the iPhone speaker via "Play on Speaker"
- **WHEN** an unselected Bluetooth speaker becomes the output
- **THEN** the tone stops on the iPhone speaker and continues on the Bluetooth speaker

#### Scenario: Unselected output without speaker fallback
- **GIVEN** the fallback is "Vibrate Only" and the current output is an unselected Bluetooth speaker
- **WHEN** an alarm rings
- **THEN** nothing is played on the Bluetooth speaker
