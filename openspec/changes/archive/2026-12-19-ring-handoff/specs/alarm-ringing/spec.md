# Spec Delta

## MODIFIED Requirements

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

## ADDED Requirements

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
