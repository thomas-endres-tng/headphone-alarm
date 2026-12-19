# Spec Delta

## RENAMED Requirements

- FROM: `### Requirement: Permitted headphones`
- TO: `### Requirement: Permitted devices`
- FROM: `### Requirement: Remembering headphones`
- TO: `### Requirement: Remembering devices`

## REMOVED Requirements

### Requirement: No unintended speaker output
**Reason**: Its "Play on Speaker" scenarios no longer exist; superseded by "No output on unselected devices".
**Migration**: Tick "iPhone Speaker" (or any device) in Alarm Devices to allow sound on it.

## ADDED Requirements

### Requirement: No output on unselected devices
The system SHALL stop alarm audio immediately (within 100 ms of the route change notification) whenever the active output differs from the output the ring decision chose, and SHALL then re-apply the ring decision. No sound SHALL ever be produced on an output that is not permitted by the device selection.

#### Scenario: Headphones removed while ringing
- **GIVEN** an alarm is playing through headphones, "iPhone Speaker" is not ticked and the fallback is "Vibrate only"
- **WHEN** the headphones are disconnected
- **THEN** sound stops, nothing is heard from the speaker, and the phone starts vibrating

#### Scenario: Headphones removed while ringing, speaker ticked
- **GIVEN** an alarm is playing through headphones and "iPhone Speaker" is ticked
- **WHEN** the headphones are disconnected and iOS switches to the speaker
- **THEN** the tone stops in the headphones and continues on the iPhone speaker

#### Scenario: Headphones reconnected while ringing
- **GIVEN** an alarm is vibrating because no ticked device was active
- **WHEN** ticked headphones connect before the alarm is stopped
- **THEN** the alarm sound plays through the headphones

#### Scenario: Unticked Bluetooth speaker takes over
- **GIVEN** an alarm is playing on the ticked iPhone speaker
- **WHEN** an unticked Bluetooth speaker becomes the output
- **THEN** sound stops and the fallback applies

## MODIFIED Requirements

### Requirement: Permitted devices
The system SHALL play alarm audio only on the active output, and only if that device is ticked in settings — or is a headphone while "Any Headphones" is ticked (matched by stable device identifier; the iPhone speaker by its kind). A route with several outputs SHALL only be used if all of them are headphones.

#### Scenario: Unselected Bluetooth device
- **GIVEN** only "AirPods Pro" is ticked and the active output is "JBL Flip" over Bluetooth
- **WHEN** an alarm becomes due
- **THEN** the fallback applies and nothing plays on "JBL Flip"

#### Scenario: Selected device
- **GIVEN** "AirPods Pro" is ticked and it is the active output
- **WHEN** an alarm becomes due
- **THEN** the alarm sound plays through "AirPods Pro"

#### Scenario: Selected Bluetooth speaker
- **GIVEN** "JBL Flip" is ticked and it is the active output
- **WHEN** an alarm becomes due
- **THEN** the alarm sound plays on "JBL Flip"

#### Scenario: Ticked device connected but not active
- **GIVEN** "JBL Flip" is ticked and connected, but iOS routes audio to unticked "Sony WH-1000XM5"
- **WHEN** an alarm becomes due
- **THEN** the fallback applies

### Requirement: Remembering devices
The system SHALL remember every output device it observes except the built-in receiver and speaker (name, stable identifier, kind, last-seen date) so it can be offered in settings even when not connected.

#### Scenario: New device seen
- **WHEN** "JBL Flip" becomes the active output for the first time
- **THEN** it appears in the "Alarm Devices" list in settings
