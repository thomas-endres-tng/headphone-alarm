# Spec Delta

## Purpose

Defines what happens when an alarm is due: the system alarm presentation, Stop and Snooze, and
how the app decides between headphone audio, vibration only, or silence.

## ADDED Requirements

### Requirement: System alarm presentation
The system SHALL present a due alarm as a system alarm (full-screen alert on the lock screen, banner when unlocked, Dynamic Island) showing the label and the buttons "Stop" and — if snooze is enabled — "Snooze". It SHALL break through Silent mode and Focus like the stock alarm.

#### Scenario: Locked phone
- **GIVEN** an enabled alarm at 07:00 and a locked phone
- **WHEN** it becomes 07:00
- **THEN** the full-screen alarm alert with the label, "Stop" and "Snooze" is shown

#### Scenario: Snooze disabled
- **GIVEN** an alarm with Snooze switched off
- **WHEN** it rings
- **THEN** only "Stop" is offered

### Requirement: Ring outcome decision
When an alarm becomes due the system SHALL decide the outcome once, from the alarm's sound and the current audio route: permitted headphones connected and a sound selected → play sound on headphones; otherwise apply the no-headphones fallback (Vibrate only or Do nothing).

#### Scenario: Headphones connected
- **GIVEN** permitted headphones are the current output and the alarm sound is "Beacon"
- **WHEN** the alarm becomes due
- **THEN** "Beacon" plays in a loop through the headphones

#### Scenario: No headphones, vibrate only
- **GIVEN** no permitted headphones are connected and the fallback is "Vibrate only"
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no sound is played through the speaker

#### Scenario: No headphones, do nothing
- **GIVEN** no permitted headphones are connected and the fallback is "Do nothing"
- **WHEN** the alarm becomes due
- **THEN** no sound and no vibration is produced and the alarm is dismissed automatically

#### Scenario: Sound "None"
- **GIVEN** the alarm sound is "None" and headphones are connected
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no tone is played

### Requirement: Ringing continues until user action
The system SHALL keep playing (or vibrating) until the user taps Stop or Snooze, or for at most 15 minutes, after which it stops automatically.

#### Scenario: Auto stop
- **GIVEN** an alarm is ringing and the user does nothing
- **WHEN** 15 minutes have elapsed
- **THEN** sound and vibration stop

### Requirement: Stop
The system SHALL immediately stop sound and vibration when Stop is tapped — on the lock screen, in the Dynamic Island, in a banner or inside the app.

#### Scenario: Stop from lock screen
- **GIVEN** an alarm is playing on headphones
- **WHEN** the user taps "Stop" on the lock-screen alert
- **THEN** the sound stops within one second

### Requirement: Snooze
The system SHALL stop sound and vibration when Snooze is tapped, show a countdown, and ring again after the alarm's snooze duration, applying the ring outcome decision afresh.

#### Scenario: Snooze then ring again
- **GIVEN** an alarm with a 9-minute snooze is ringing
- **WHEN** the user taps "Snooze"
- **THEN** it stops, and rings again 9 minutes later

#### Scenario: Headphones removed during snooze
- **GIVEN** an alarm was snoozed while headphones were connected and the fallback is "Vibrate only"
- **WHEN** the snooze ends and the headphones are no longer connected
- **THEN** the phone only vibrates

### Requirement: One-time alarms switch off
The system SHALL switch a non-repeating alarm off after it has been stopped; repeating alarms SHALL stay on and be scheduled for the next matching day.

#### Scenario: One-time alarm
- **GIVEN** a non-repeating alarm at 06:00
- **WHEN** it rings and the user taps Stop
- **THEN** its toggle shows off in the list

#### Scenario: Repeating alarm
- **GIVEN** an alarm repeating on weekdays rang on Friday
- **WHEN** the user taps Stop
- **THEN** it stays on and next rings on Monday

### Requirement: Next occurrence calculation
The system SHALL compute the next ring date as the first future instant matching the alarm's hour, minute and repeat days in the device's current time zone; a non-repeating alarm whose time already passed today SHALL ring tomorrow.

#### Scenario: Time already passed today
- **GIVEN** it is 08:00 and a non-repeating alarm is set to 07:00
- **WHEN** the alarm is saved
- **THEN** the next ring date is tomorrow at 07:00

#### Scenario: Weekly repeat
- **GIVEN** it is Friday 08:00 and an alarm repeats on Mondays at 07:00
- **WHEN** the next ring date is computed
- **THEN** it is the coming Monday 07:00

### Requirement: App availability warning
The system SHALL inform the user that headphone audio requires the app not to be force-quit, and SHALL show a warning on the Alarms screen if audio keep-alive could not be established while alarms are enabled.

#### Scenario: Keep-alive failure
- **GIVEN** at least one alarm is enabled
- **WHEN** the audio session cannot be activated
- **THEN** a warning banner explains that alarms may ring without headphone sound
