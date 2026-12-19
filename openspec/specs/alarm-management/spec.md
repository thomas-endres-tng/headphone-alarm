# alarm-management Specification

## Purpose

Lets the user create, edit, delete, enable and disable alarms with the same screens, defaults,
wording and behaviour as the Alarms tab of the stock iOS Clock app.

## Requirements

### Requirement: Alarm list
The system SHALL show all alarms in a single list sorted by time of day (earliest first). Each row SHALL show the time in large digits (respecting the device's 12/24-hour setting), a subtitle made of the label followed by the repeat summary, and an on/off toggle.

#### Scenario: Sorting by time of day
- **GIVEN** alarms at 07:30, 06:00 and 22:15
- **WHEN** the user opens the Alarms screen
- **THEN** the rows are shown in the order 06:00, 07:30, 22:15

#### Scenario: Subtitle with repeat
- **GIVEN** an alarm labelled "Gym" repeating Monday to Friday
- **WHEN** the list is shown
- **THEN** its subtitle reads "Gym, weekdays"

#### Scenario: Subtitle without repeat
- **GIVEN** an alarm labelled "Alarm" that never repeats
- **WHEN** the list is shown
- **THEN** its subtitle reads "Alarm"

#### Scenario: Disabled alarm appearance
- **WHEN** an alarm is switched off
- **THEN** its time and subtitle are rendered in a dimmed (secondary) colour

### Requirement: Empty state
The system SHALL show the text "No Alarms" centred on the screen when there are no alarms.

#### Scenario: No alarms
- **GIVEN** no alarms exist
- **WHEN** the user opens the Alarms screen
- **THEN** "No Alarms" is displayed and the Edit button is hidden

### Requirement: Add alarm
The system SHALL offer a "+" button that opens an "Add Alarm" sheet with Cancel and Save. Defaults: current time, Repeat "Never", Label "Alarm", default sound, Snooze on. Saving SHALL create the alarm switched on.

#### Scenario: Save new alarm
- **WHEN** the user taps "+", picks 06:45 on the wheel and taps Save
- **THEN** a new enabled alarm at 06:45 appears in the list and is scheduled

#### Scenario: Cancel new alarm
- **WHEN** the user taps "+" and then Cancel
- **THEN** no alarm is created

### Requirement: Edit alarm
The system SHALL open an "Edit Alarm" sheet when the user taps an alarm row while the list is in Edit mode, or taps the row directly. The sheet SHALL contain the same fields as "Add Alarm" plus a red "Delete Alarm" button. Saving an edited alarm SHALL switch it on.

#### Scenario: Change time of a disabled alarm
- **GIVEN** a disabled alarm at 07:00
- **WHEN** the user edits it to 07:10 and taps Save
- **THEN** the alarm shows 07:10, is enabled and is rescheduled

#### Scenario: Delete from edit sheet
- **WHEN** the user taps "Delete Alarm" in the edit sheet
- **THEN** the sheet closes, the alarm is removed and any pending ring is cancelled

### Requirement: Edit mode and swipe to delete
The system SHALL provide an Edit/Done button that toggles list edit mode with delete controls, and SHALL support swipe-to-delete on rows.

#### Scenario: Swipe to delete
- **WHEN** the user swipes an alarm row left and taps Delete
- **THEN** the alarm is removed and unscheduled

### Requirement: Enable toggle
The system SHALL schedule an alarm when its toggle is switched on and cancel it when switched off, without opening the editor.

#### Scenario: Toggle off
- **GIVEN** an enabled alarm
- **WHEN** the user switches its toggle off
- **THEN** the alarm no longer rings at its next time

### Requirement: Repeat selection
The system SHALL let the user choose any combination of weekdays from a "Repeat" list with entries "Every Sunday" … "Every Saturday", ordered by the user's locale first weekday, each with a checkmark.

#### Scenario: Pick days
- **WHEN** the user checks "Every Monday" and "Every Wednesday"
- **THEN** the Repeat row shows "Mon Wed"

### Requirement: Repeat summary wording
The system SHALL summarise repeat rules exactly like iOS: none → "Never"; all seven days → "Every day"; Mon–Fri → "Weekdays"; Sat+Sun → "Weekends"; one day → "Every <Day>"; otherwise short day names in locale week order separated by spaces. In the list subtitle the summary is lower-cased where iOS does ("weekdays", "every day", "weekends").

#### Scenario: Single day
- **WHEN** only Sunday is selected
- **THEN** the summary is "Every Sunday"

#### Scenario: Every day
- **WHEN** all seven days are selected
- **THEN** the summary is "Every day"

#### Scenario: Weekends
- **WHEN** Saturday and Sunday are selected
- **THEN** the summary is "Weekends"

### Requirement: Label
The system SHALL let the user enter a label in a text field; an empty label SHALL be stored as "Alarm".

#### Scenario: Clearing the label
- **WHEN** the user clears the label and saves
- **THEN** the alarm label is "Alarm"

### Requirement: Sound selection
The system SHALL show a "Sound" list of bundled tones with a checkmark on the selected one and a "None" option, and SHALL preview the tone when tapped — only on the active output if it is a ticked device.

#### Scenario: Preview without headphones
- **GIVEN** the active output is not a ticked device
- **WHEN** the user taps a tone in the Sound list
- **THEN** the tone is selected but no preview sound is played

#### Scenario: Preview on speaker
- **GIVEN** the active output is the iPhone speaker and "iPhone Speaker" is ticked
- **WHEN** the user taps a tone in the Sound list
- **THEN** the tone is previewed on the iPhone speaker

### Requirement: Snooze option
The system SHALL show a "Snooze" switch (default on) and, when on, let the user pick a snooze duration from 1 to 15 minutes (default 9 minutes).

#### Scenario: Default snooze
- **WHEN** a new alarm is created without touching Snooze
- **THEN** snooze is on with 9 minutes

### Requirement: Persistence
The system SHALL persist alarms across app launches and device restarts and SHALL re-schedule all enabled alarms on launch.

#### Scenario: Relaunch
- **GIVEN** three alarms were created
- **WHEN** the app is terminated and relaunched
- **THEN** the same three alarms with identical settings are listed

### Requirement: Alarm permission
The system SHALL request alarm permission the first time an alarm is enabled and, if denied, SHALL show an explanation with a button that opens the app's page in iOS Settings.

#### Scenario: Permission denied
- **GIVEN** alarm permission was denied
- **WHEN** the user opens the Alarms screen
- **THEN** a banner explains that alarms cannot ring and offers "Open Settings"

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
