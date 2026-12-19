# countdown-timer Specification

## Purpose

Lets the user run one or more countdown timers like the Timers tab of the stock iOS Clock app;
a finished timer rings with the system timer alert and plays sound only on the alarm devices the user ticked.

## Requirements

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

### Requirement: Label and sound
The system SHALL offer a "Label" text field and a "When Timer Ends" list with the bundled tones and "None"; tapping a tone previews it only on the active output if it is a ticked device.

#### Scenario: Label defaults to duration
- **WHEN** a 5-minute timer is started without a label
- **THEN** its row shows "5 min" as its label

### Requirement: Start a timer
The system SHALL start a countdown for the picked duration, show it in a list of active timers (remaining time, label, progress ring around a pause/resume button) and show a Lock Screen / Dynamic Island countdown.

#### Scenario: Start
- **WHEN** the user picks 0 h 5 min 0 s and taps "Start"
- **THEN** an active timer shows "4:59" after one second and counts down

### Requirement: Multiple timers
The system SHALL allow several timers to run at the same time, listed by remaining time (soonest first).

#### Scenario: Two timers
- **GIVEN** a 10-minute timer is running
- **WHEN** the user starts a 3-minute timer
- **THEN** both are listed with the 3-minute timer first

### Requirement: Pause, resume and cancel
The system SHALL pause a running timer (orange pause button → green play button), resume it from the paused remaining time, and cancel it by swiping and tapping "Delete".

#### Scenario: Pause and resume
- **GIVEN** a timer with 2:00 remaining
- **WHEN** the user pauses it, waits 30 s and resumes it
- **THEN** it continues from 2:00

#### Scenario: Cancel
- **WHEN** the user swipes an active timer and taps "Delete"
- **THEN** it disappears and will not ring

### Requirement: Recents
The system SHALL list recently started timers (newest first, duplicates of the same duration and label merged, at most 10) under "Recents", each with a green play button that starts it again, and allow deleting them by swipe.

#### Scenario: Restart from recents
- **GIVEN** "5 min" is in Recents
- **WHEN** the user taps its play button
- **THEN** a new 5-minute timer starts

### Requirement: Timer end alert
When a timer reaches zero the system SHALL present the system timer alert with the label, "Stop" and "Repeat", breaking through Silent mode and Focus. "Repeat" SHALL restart the same duration; "Stop" SHALL remove the timer.

#### Scenario: Repeat
- **GIVEN** a 5-minute timer is ringing
- **WHEN** the user taps "Repeat"
- **THEN** sound stops and the timer counts down 5 minutes again

#### Scenario: Stop
- **GIVEN** a timer is ringing
- **WHEN** the user taps "Stop"
- **THEN** sound stops and the timer is no longer listed as active

### Requirement: Timer sound follows the alarm audio rules
A finished timer SHALL use exactly the same ring outcome rules as alarms: tone on the active output if it is a permitted device, otherwise the fallback (Vibrate Only / Do Nothing); unselected outputs are never used; a route change while ringing stops the tone and re-applies the rules; auto-stop after 15 minutes.

#### Scenario: Timer ends without headphones
- **GIVEN** the active output is not a ticked device and the fallback is "Vibrate Only"
- **WHEN** a timer ends
- **THEN** the phone vibrates and no sound is played

#### Scenario: Timer ends with Do Nothing
- **GIVEN** the active output is not a ticked device and the fallback is "Do Nothing"
- **WHEN** a timer ends
- **THEN** no sound or vibration is produced and the timer is removed

#### Scenario: Timer ends on speaker
- **GIVEN** "JBL Flip" is ticked and the active output
- **WHEN** a timer with sound "Pulse" ends
- **THEN** "Pulse" plays on "JBL Flip"

### Requirement: Timers survive restarts
The system SHALL keep running and paused timers across app restarts and SHALL drop timers that finished while the app was not running.

#### Scenario: Relaunch with running timer
- **GIVEN** a 10-minute timer had 8 minutes left when the app was terminated
- **WHEN** the app is relaunched 3 minutes later
- **THEN** the timer shows about 5 minutes remaining
