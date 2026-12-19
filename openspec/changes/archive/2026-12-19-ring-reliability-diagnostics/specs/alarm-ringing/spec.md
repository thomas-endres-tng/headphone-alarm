# Spec Delta

## ADDED Requirements

### Requirement: Ringing survives audio interruptions
The system SHALL resume the alarm or timer tone on the same output when an audio interruption (phone call, Siri, another app) or a reset of the iOS media services ends while it is still ringing, provided that output is still the active and permitted one.

#### Scenario: Siri interrupts a ringing alarm
- **GIVEN** an alarm is playing through permitted AirPods
- **WHEN** Siri interrupts and finishes
- **THEN** the alarm tone continues in the AirPods

#### Scenario: Route changed during the interruption
- **GIVEN** an alarm was playing through AirPods when a call interrupted it
- **WHEN** the call ends after the AirPods were disconnected
- **THEN** the tone is not resumed on another output and the ring decision is re-applied
