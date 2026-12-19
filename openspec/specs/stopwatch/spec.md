# stopwatch Specification

## Purpose

Measures elapsed time with lap times exactly like the Stopwatch tab of the stock iOS Clock app,
including running in the background and across app restarts.

## Requirements

### Requirement: Elapsed time display
The system SHALL display the elapsed time as minutes, seconds and hundredths ("00:00,00", using the locale's decimal separator) and SHALL prepend hours ("1:00:00,00") once one hour has elapsed. The display SHALL update continuously while running.

#### Scenario: Initial display
- **WHEN** the stopwatch has never been started
- **THEN** it shows "00:00,00" (German locale) or "00:00.00" (US locale)

#### Scenario: Over an hour
- **GIVEN** 1 h 2 min 3.45 s have elapsed
- **THEN** it shows "1:02:03,45" (German locale)

### Requirement: Digital and analog faces
The system SHALL let the user swipe horizontally between a digital face and an analog dial (seconds hand, minutes sub-dial), with page dots.

#### Scenario: Swipe to analog
- **WHEN** the user swipes left on the digital time
- **THEN** the analog dial is shown and keeps running

### Requirement: Start and Stop
The system SHALL show a right-hand round button "Start" (green) when idle or stopped and "Stop" (red) while running. Stop SHALL freeze the time; Start SHALL continue from the frozen time.

#### Scenario: Stop and continue
- **GIVEN** the stopwatch ran for 10 s and was stopped
- **WHEN** the user taps "Start" and waits 5 s
- **THEN** it shows about 15 s

### Requirement: Lap and Reset
The system SHALL show a left-hand round grey button: "Lap" while running, "Reset" when stopped with a non-zero time, and a disabled "Lap" when idle. Lap SHALL record the current lap; Reset SHALL clear time and laps.

#### Scenario: Disabled when idle
- **WHEN** the stopwatch shows "00:00,00"
- **THEN** the left button reads "Lap" and is disabled

#### Scenario: Reset
- **GIVEN** the stopwatch is stopped at 42 s with 3 laps
- **WHEN** the user taps "Reset"
- **THEN** it shows "00:00,00" and the lap list is empty

### Requirement: Lap list
The system SHALL list laps newest first as "Lap N" with the lap's own duration. While running, the current, still-counting lap SHALL be shown at the top. When at least two laps are completed, the fastest completed lap SHALL be shown in green and the slowest in red.

#### Scenario: Current lap row
- **GIVEN** the stopwatch is running and the user tapped "Lap" once
- **THEN** the list shows "Lap 2" (counting) above "Lap 1"

#### Scenario: Fastest and slowest
- **GIVEN** completed laps of 10 s, 8 s and 12 s
- **THEN** the 8 s lap is green and the 12 s lap is red

#### Scenario: Single completed lap has no colours
- **GIVEN** exactly one completed lap
- **THEN** no lap is coloured

### Requirement: Runs in background and across restarts
The system SHALL keep measuring while the app is in the background, suspended or terminated, and SHALL restore the stopwatch state (including laps) on relaunch.

#### Scenario: Terminated while running
- **GIVEN** the stopwatch was running at 5 s when the app was terminated
- **WHEN** the app is relaunched 60 s later
- **THEN** the stopwatch is running and shows about 65 s
