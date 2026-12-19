# Spec Delta

## Purpose

Gives the user control over which headphones may play alarms and what happens when no permitted
headphones are connected at ring time.

## ADDED Requirements

### Requirement: Settings entry point
The system SHALL provide a Settings screen reachable from a gear button in the Alarms screen's navigation bar.

#### Scenario: Open settings
- **WHEN** the user taps the gear button
- **THEN** the Settings screen opens with the sections "Alarm Headphones" and "No Headphones Connected"

### Requirement: Headphone selection
The system SHALL list "Any Headphones" plus all remembered headphones (name, kind icon, "Connected" badge for the current output) and let the user select "Any Headphones" or one or more specific devices. Default: "Any Headphones".

#### Scenario: Select a specific device
- **GIVEN** "AirPods Pro" and "Sony WH-1000XM5" are remembered
- **WHEN** the user checks "AirPods Pro"
- **THEN** "Any Headphones" becomes unchecked and only "AirPods Pro" may play alarms

#### Scenario: Deselect last device
- **GIVEN** only "AirPods Pro" is selected
- **WHEN** the user unchecks it
- **THEN** "Any Headphones" becomes selected again

#### Scenario: Forget device
- **WHEN** the user swipes a remembered device and taps "Forget"
- **THEN** it disappears from the list and from the selection

### Requirement: Test sound
The system SHALL offer a "Play Test Sound" action that plays the default tone for 3 seconds if permitted headphones are connected, and otherwise shows "No permitted headphones connected" without using the speaker.

#### Scenario: Test without headphones
- **GIVEN** only the speaker is available
- **WHEN** the user taps "Play Test Sound"
- **THEN** a message says no permitted headphones are connected and no sound is played

### Requirement: Fallback behaviour
The system SHALL let the user choose exactly one of "Vibrate Only" (default) and "Do Nothing" for the case that no permitted headphones are connected when an alarm rings.

#### Scenario: Change fallback
- **WHEN** the user selects "Do Nothing"
- **THEN** subsequent alarms without permitted headphones produce neither sound nor vibration

### Requirement: Settings persistence
The system SHALL persist all settings across launches.

#### Scenario: Relaunch keeps settings
- **GIVEN** the fallback is "Do Nothing" and "AirPods Pro" is selected
- **WHEN** the app is relaunched
- **THEN** both settings are unchanged
