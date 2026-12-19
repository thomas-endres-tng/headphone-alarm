# headphone-audio-routing Specification

## Purpose

Guarantees that audible alarm sound only ever reaches headphones the user has permitted, and
never the built-in speaker, receiver, AirPlay, CarPlay or HDMI outputs.

## Requirements

### Requirement: Headphone output classification
The system SHALL treat only these output kinds as headphones: wired headphones (3.5 mm / Lightning / USB-C headset), Bluetooth A2DP, Bluetooth LE audio and Bluetooth hands-free outputs, and USB audio. Built-in speaker, built-in receiver, AirPlay, CarPlay, HDMI and line-out SHALL never count as headphones.

#### Scenario: Speaker only
- **GIVEN** the current output is the built-in speaker
- **WHEN** the route is evaluated
- **THEN** no headphones are considered connected

#### Scenario: AirPlay
- **GIVEN** the current output is an AirPlay speaker
- **WHEN** the route is evaluated
- **THEN** no headphones are considered connected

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

### Requirement: Silent keep-alive
The system SHALL keep its audio session alive in the background while at least one alarm is enabled, without producing audible output and without interrupting other apps' audio, so that it can play through headphones when an alarm fires. It SHALL release the session when no alarm is enabled.

#### Scenario: Music keeps playing
- **GIVEN** an alarm is enabled and the user listens to music in another app
- **WHEN** the app is in the background
- **THEN** the music continues uninterrupted

#### Scenario: No enabled alarms
- **WHEN** the last enabled alarm is switched off
- **THEN** the background audio session is deactivated

### Requirement: Volume
The system SHALL play alarm audio at the current media volume of the headphones and SHALL duck other apps' audio while ringing.

#### Scenario: Music playing at ring time
- **GIVEN** music is playing on the headphones from another app
- **WHEN** the alarm rings
- **THEN** the music is lowered and the alarm tone is audible above it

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
