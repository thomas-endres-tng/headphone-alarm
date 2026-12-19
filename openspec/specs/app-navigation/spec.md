# app-navigation Specification

## Purpose

Defines the start screen: a tab bar like the stock iOS Clock app that gives access to Alarms,
Stopwatch and Timers and remembers which one was used last.

## Requirements

### Requirement: Tab bar start screen
The system SHALL show a bottom tab bar with the tabs "Alarms", "Stopwatch" and "Timers" (in this order, with the stock SF Symbols alarm, stopwatch and timer) on every launch.

#### Scenario: Tabs visible
- **WHEN** the app is opened
- **THEN** the tab bar shows "Alarms", "Stopwatch" and "Timers" and exactly one tab is selected

### Requirement: Restore last-used tab
The system SHALL reopen on the tab that was selected when the app was last used; on the very first launch it SHALL open on "Alarms".

#### Scenario: First launch
- **GIVEN** the app was never opened before
- **WHEN** it is launched
- **THEN** the "Alarms" tab is selected

#### Scenario: Relaunch after using Timers
- **GIVEN** the user switched to "Timers" and the app was then terminated
- **WHEN** the app is launched again
- **THEN** the "Timers" tab is selected

### Requirement: Tabs keep their state
The system SHALL keep each tab's state (running stopwatch, running timers, open alarm list) when switching tabs.

#### Scenario: Stopwatch keeps running
- **GIVEN** the stopwatch is running
- **WHEN** the user switches to "Alarms" and back to "Stopwatch"
- **THEN** the stopwatch is still running and shows the total elapsed time

### Requirement: Ringing overlays every tab
The system SHALL present the in-app ringing screen for alarms and timers regardless of the selected tab.

#### Scenario: Timer ends while on Alarms tab
- **GIVEN** the app is in the foreground on the "Alarms" tab
- **WHEN** a timer ends
- **THEN** the ringing screen with "Stop" and "Repeat" appears
