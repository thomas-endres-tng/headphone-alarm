# Spec Delta

## ADDED Requirements

### Requirement: Alarm volume
The system SHALL offer an "Alarm Volume" slider from 5 % to 100 % (default 100 %) that applies to all alarms and timers, SHALL persist it, and SHALL play a short preview of the default tone at the new volume when the slider is released (only on a permitted device). The footer SHALL explain that the app raises a lower device volume to the alarm volume while ringing and restores it afterwards.

#### Scenario: Default
- **WHEN** the app is used for the first time
- **THEN** the alarm volume is 100 %

#### Scenario: Preview after adjusting
- **GIVEN** permitted AirPods are the active output
- **WHEN** the user drags the slider to 40 % and releases it
- **THEN** a short preview plays in the AirPods at 40 % of full volume

#### Scenario: Preview with low device volume
- **GIVEN** the alarm volume is 60 % and the current device volume is 30 %
- **WHEN** the user releases the slider
- **THEN** the preview is boosted towards 60 % without changing the device volume

#### Scenario: Persisted
- **GIVEN** the alarm volume was set to 40 %
- **WHEN** the app is relaunched
- **THEN** the slider shows 40 %
