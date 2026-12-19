# Spec Delta

## Purpose

Guarantees that audible alarm sound only ever reaches headphones the user has permitted, and
never the built-in speaker, receiver, AirPlay, CarPlay or HDMI outputs.

## ADDED Requirements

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

### Requirement: Permitted headphones
The system SHALL play alarm audio only if the current output is a headphone that is permitted by settings: any headphone when "Any headphones" is selected, otherwise only devices in the user's selection (matched by stable device identifier).

#### Scenario: Unselected Bluetooth device
- **GIVEN** the selection contains only "AirPods Pro" and the current output is "JBL Flip" over Bluetooth
- **WHEN** an alarm becomes due
- **THEN** the alarm is treated as "no headphones connected"

#### Scenario: Selected device
- **GIVEN** the selection contains "AirPods Pro" and it is the current output
- **WHEN** an alarm becomes due
- **THEN** the alarm sound plays through "AirPods Pro"

### Requirement: Never fall back to the speaker
The system SHALL stop alarm audio immediately (within 100 ms of the route change notification) when the permitted headphones disconnect while ringing, and SHALL continue with the no-headphones fallback instead of letting iOS reroute audio to the speaker.

#### Scenario: Headphones removed while ringing
- **GIVEN** an alarm is playing through headphones and the fallback is "Vibrate only"
- **WHEN** the headphones are disconnected
- **THEN** sound stops, nothing is heard from the speaker, and the phone starts vibrating

#### Scenario: Headphones reconnected while ringing
- **GIVEN** an alarm is vibrating because no headphones were connected
- **WHEN** permitted headphones connect before the alarm is stopped
- **THEN** the alarm sound starts playing through the headphones

### Requirement: Remembering headphones
The system SHALL remember every headphone output it observes (name, stable identifier, kind, last-seen date) so it can be offered in settings even when not connected.

#### Scenario: New device seen
- **WHEN** "Sony WH-1000XM5" becomes the current output for the first time
- **THEN** it appears in the list of known headphones in settings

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
