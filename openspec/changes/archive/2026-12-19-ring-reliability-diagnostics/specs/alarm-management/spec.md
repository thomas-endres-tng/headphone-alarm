# Spec Delta

## ADDED Requirements

### Requirement: Scheduling errors are visible
The system SHALL show a banner on the Alarms screen when an alarm or timer could not be scheduled with the system for a reason other than missing permission, stating the reason; the banner SHALL disappear after the next successful scheduling.

#### Scenario: System refuses an alarm
- **GIVEN** the system rejects scheduling an alarm
- **WHEN** the user saves the alarm
- **THEN** a banner explains that the alarm could not be scheduled and why

#### Scenario: Recovery
- **GIVEN** the scheduling error banner is visible
- **WHEN** an alarm is scheduled successfully
- **THEN** the banner disappears
