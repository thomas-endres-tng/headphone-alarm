# Spec Delta

## MODIFIED Requirements

### Requirement: Duration picker
The system SHALL offer three wheels — hours (0–23), minutes (0–59), seconds (0–59) labelled "hours", "min", "sec" — with a green "Start" button (disabled while the duration is zero) and a grey "Cancel" button that cancels the most recently started active timer and is disabled while no timer is active. Default: 15 min.

#### Scenario: Zero duration
- **WHEN** all wheels are at 0
- **THEN** "Start" is disabled

#### Scenario: Cancel running timer
- **GIVEN** a 5-minute timer and then a 3-minute timer were started
- **WHEN** the user taps "Cancel"
- **THEN** the 3-minute timer is cancelled and the 5-minute timer keeps running

#### Scenario: Nothing to cancel
- **WHEN** no timer is active
- **THEN** "Cancel" is disabled
