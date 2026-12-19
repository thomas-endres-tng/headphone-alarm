# Spec Delta

## ADDED Requirements

### Requirement: Live route evaluation
The system SHALL read the current audio route from the operating system at every ring decision, tone preview, opening of Settings and app activation, and SHALL NOT rely solely on route-change notifications. Newly observed devices SHALL be remembered at these moments too.

#### Scenario: Headphones connected while no notification was delivered
- **GIVEN** AirPods became the active output while the app received no route-change notification
- **WHEN** an alarm becomes due
- **THEN** the alarm plays through the AirPods

#### Scenario: Device appears when Settings opens
- **GIVEN** AirPods are the active output but the app has not seen them yet
- **WHEN** the user opens Settings
- **THEN** "AirPods" is listed as connected
