# Spec Delta

## ADDED Requirements

### Requirement: Ringing volume
When a tone starts ringing, the system SHALL make it sound at the alarm volume as a fraction of full volume, independent of the current device volume: by scaling its own playback when the device is louder, and by raising the device volume to the alarm volume when the device is quieter — restoring the previous device volume when the occurrence ends. If raising the device volume is not possible, it SHALL amplify its own tone by at most 4×.

#### Scenario: Device louder than alarm volume
- **GIVEN** the alarm volume is 30 % and the AirPods' current volume is 60 %
- **WHEN** an alarm rings
- **THEN** it plays at 30 % of full volume (half of the current volume)

#### Scenario: Device quieter than alarm volume (low volume for sleeping)
- **GIVEN** the alarm volume is 100 % and the AirPods' current volume is 15 %
- **WHEN** an alarm rings
- **THEN** the device volume is raised to 100 % and the alarm plays at full volume

#### Scenario: Volume restored afterwards
- **GIVEN** the device volume was raised from 15 % for a ringing alarm
- **WHEN** the user taps Stop or Snooze
- **THEN** the device volume returns to 15 %

#### Scenario: Raising not possible
- **GIVEN** the alarm volume is 100 %, the current volume is 15 % and iOS refuses the volume change
- **WHEN** an alarm rings
- **THEN** the tone is amplified 4× (≈ 60 %)

#### Scenario: Timers use the same volume
- **GIVEN** the alarm volume is 50 % and the current volume is 100 %
- **WHEN** a timer ends in the AirPods
- **THEN** it plays at 50 % of full volume
