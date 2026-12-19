# alarm-settings Specification

## Purpose

Gives the user control over which headphones may play alarms and what happens when no permitted
headphones are connected at ring time.

## Requirements

### Requirement: Settings entry point
The system SHALL provide a Settings screen reachable from a gear button in the Alarms screen's navigation bar.

#### Scenario: Open settings
- **WHEN** the user taps the gear button
- **THEN** the Settings screen opens with the sections "Alarm Headphones" and "No Headphones Connected"

### Requirement: Test sound
The system SHALL offer a "Play Test Sound" action that plays the default tone for 3 seconds on the active output if it is a ticked device, and otherwise shows "No selected device connected" without playing anything.

#### Scenario: Test without headphones
- **GIVEN** only the iPhone speaker is active and "iPhone Speaker" is not ticked
- **WHEN** the user taps "Play Test Sound"
- **THEN** a message says no selected device is connected and no sound is played

#### Scenario: Test on speaker
- **GIVEN** only the iPhone speaker is active and "iPhone Speaker" is ticked
- **WHEN** the user taps "Play Test Sound"
- **THEN** the default tone plays on the iPhone speaker for 3 seconds

### Requirement: Settings persistence
The system SHALL persist all settings across launches.

#### Scenario: Relaunch keeps settings
- **GIVEN** the fallback is "Do Nothing" and "AirPods Pro" is selected
- **WHEN** the app is relaunched
- **THEN** both settings are unchanged

### Requirement: Alarm device selection
The system SHALL show an "Alarm Devices" list with "Any Headphones", an always-present "iPhone Speaker" row and every remembered output device of any kind (name, kind icon, "Connected" badge for the active output). Any number of rows can be ticked. Default: only "Any Headphones".

#### Scenario: Select a specific device
- **GIVEN** "AirPods Pro" and "Sony WH-1000XM5" are remembered and "Any Headphones" is ticked
- **WHEN** the user ticks "AirPods Pro"
- **THEN** "Any Headphones" becomes unticked and only "AirPods Pro" may play alarms

#### Scenario: Several devices of different kinds
- **WHEN** the user ticks "AirPods Pro", "JBL Flip" and "iPhone Speaker"
- **THEN** alarms may play on whichever of these three is the active output

#### Scenario: Ticking a non-headphone keeps Any Headphones
- **GIVEN** "Any Headphones" is ticked
- **WHEN** the user ticks "iPhone Speaker"
- **THEN** both "Any Headphones" and "iPhone Speaker" are ticked

#### Scenario: Ticking Any Headphones again
- **GIVEN** "AirPods Pro" and "iPhone Speaker" are ticked
- **WHEN** the user ticks "Any Headphones"
- **THEN** "AirPods Pro" is unticked (covered by Any Headphones) and "iPhone Speaker" stays ticked

#### Scenario: Deselect last device
- **GIVEN** only "AirPods Pro" is ticked
- **WHEN** the user unticks it
- **THEN** "Any Headphones" becomes ticked again

#### Scenario: Forget device
- **WHEN** the user swipes a remembered device and taps "Forget"
- **THEN** it disappears from the list and from the selection; "iPhone Speaker" cannot be forgotten

### Requirement: Fallback when no selected device is active
The system SHALL let the user choose exactly one of "Vibrate Only" (default) and "Do Nothing" for the case that the active output is not a ticked device when an alarm or timer rings. Settings stored with the former "Play on Speaker" option SHALL migrate to "Vibrate Only" with "iPhone Speaker" ticked.

#### Scenario: Change fallback
- **WHEN** the user selects "Do Nothing"
- **THEN** subsequent alarms without a selected device produce neither sound nor vibration

#### Scenario: Default
- **WHEN** the app is used for the first time
- **THEN** "Vibrate Only" is selected

#### Scenario: Migration from Play on Speaker
- **GIVEN** settings saved by a version with "Play on Speaker" selected
- **WHEN** the app starts
- **THEN** the fallback is "Vibrate Only" and "iPhone Speaker" is ticked
