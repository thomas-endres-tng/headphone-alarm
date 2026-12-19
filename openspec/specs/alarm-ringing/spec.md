# alarm-ringing Specification

## Purpose

Defines what happens when an alarm is due: the system alarm presentation, Stop and Snooze, and
how the app decides between headphone audio, vibration only, or silence.

## Requirements

### Requirement: System alarm presentation
The system SHALL present a due alarm as a system alarm (full-screen alert on the lock screen, banner when unlocked, Dynamic Island) showing the label and the buttons "Stop" and — if snooze is enabled — "Snooze", breaking through Silent mode and Focus. When the app is running and decides to play a tone or to stay silent, it SHALL dismiss that system alert immediately, because iOS routes all audio to the speaker while the alert is shown.

#### Scenario: Locked phone
- **GIVEN** an enabled alarm at 07:00, a locked phone and no selected device active ("Vibrate Only")
- **WHEN** it becomes 07:00
- **THEN** the full-screen alarm alert with the label, "Stop" and "Snooze" is shown and the phone vibrates

#### Scenario: Snooze disabled
- **GIVEN** an alarm with Snooze switched off
- **WHEN** it rings
- **THEN** only "Stop" is offered

#### Scenario: Hand-off to headphones
- **GIVEN** the app is running and ticked AirPods are the active output
- **WHEN** an alarm fires
- **THEN** the system alert is dismissed and the tone plays in the AirPods instead of the speaker

#### Scenario: App not running
- **GIVEN** the app was swiped away
- **WHEN** an alarm fires
- **THEN** the system alert is shown silently as a backup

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

### Requirement: Ring outcome by selected device
When an alarm becomes due the system SHALL decide the outcome from the alarm's sound and the active output: active output is a permitted device and a sound is selected → play the sound on it; otherwise apply the fallback (Vibrate Only or Do Nothing).

#### Scenario: Headphones connected
- **GIVEN** permitted headphones are the current output and the alarm sound is "Beacon"
- **WHEN** the alarm becomes due
- **THEN** "Beacon" plays in a loop through the headphones

#### Scenario: Ticked iPhone speaker
- **GIVEN** the active output is the iPhone speaker and "iPhone Speaker" is ticked
- **WHEN** the alarm with sound "Beacon" becomes due
- **THEN** "Beacon" plays in a loop on the iPhone speaker

#### Scenario: No selected device, vibrate only
- **GIVEN** the active output is not a ticked device and the fallback is "Vibrate only"
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no sound is played

#### Scenario: No selected device, do nothing
- **GIVEN** the active output is not a ticked device and the fallback is "Do nothing"
- **WHEN** the alarm becomes due
- **THEN** no sound and no vibration is produced and the alarm is dismissed automatically

#### Scenario: Sound "None"
- **GIVEN** the alarm sound is "None" and a ticked device is active
- **WHEN** the alarm becomes due
- **THEN** the phone vibrates repeatedly and no tone is played

### Requirement: Ringing survives audio interruptions
The system SHALL resume the alarm or timer tone on the same output when an audio interruption (phone call, Siri, another app) or a reset of the iOS media services ends while it is still ringing, provided that output is still the active and permitted one.

#### Scenario: Siri interrupts a ringing alarm
- **GIVEN** an alarm is playing through permitted AirPods
- **WHEN** Siri interrupts and finishes
- **THEN** the alarm tone continues in the AirPods

#### Scenario: Route changed during the interruption
- **GIVEN** an alarm was playing through AirPods when a call interrupted it
- **WHEN** the call ends after the AirPods were disconnected
- **THEN** the tone is not resumed on another output and the ring decision is re-applied

### Requirement: Ringing notification after hand-off
While the app rings itself after a hand-off, the system SHALL show a Lock Screen notification with the label and the actions "Stop" and "Snooze" (alarms with snooze) or "Repeat" (timers), without notification sound, and SHALL remove it when ringing ends. Tapping an action SHALL act exactly like the corresponding button.

#### Scenario: Stop from the notification
- **GIVEN** an alarm plays in the AirPods after a hand-off
- **WHEN** the user taps "Stop" on the Lock Screen notification
- **THEN** the tone stops and the notification disappears

#### Scenario: Timer Repeat from the notification
- **GIVEN** a timer plays in the AirPods after a hand-off
- **WHEN** the user taps "Repeat"
- **THEN** the tone stops and the timer counts down its full duration again

### Requirement: Snoozing a handed-off alarm
When a handed-off alarm is snoozed, the system SHALL schedule a one-off system alarm for the snooze time with the same label, sound and snooze setting; when it fires it SHALL be handled like the original alarm (incl. hand-off), and stopping it SHALL finish the original alarm (one-time alarms switch off). Disabling or deleting the alarm SHALL cancel a pending snooze.

#### Scenario: Snooze and ring again
- **GIVEN** a one-time alarm with 9-minute snooze plays in the AirPods after a hand-off
- **WHEN** the user taps "Snooze" and waits 9 minutes
- **THEN** it rings again in the AirPods, and after "Stop" its toggle is off

#### Scenario: Disable while snoozed
- **GIVEN** an alarm is snoozed
- **WHEN** the user switches it off
- **THEN** it does not ring at the end of the snooze time

### Requirement: Do Nothing produces nothing
When the ring decision is "Do Nothing", the system SHALL dismiss the system alert immediately so that neither sound nor vibration continues.

#### Scenario: Do Nothing with system alert
- **GIVEN** no selected device is active and the fallback is "Do Nothing"
- **WHEN** an alarm fires while the app is running
- **THEN** the system alert is dismissed at once and the phone does not keep vibrating
