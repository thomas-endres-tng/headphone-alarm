import Foundation
import Testing
@testable import AlarmCore

@Suite("Repeat summary wording")
struct RepeatSummaryTests {
    let summary = RepeatSummary(calendar: TestCalendar.berlin(firstWeekday: 1))

    static let editorCases: [(Set<Weekday>, String)] = [
        (Set<Weekday>(), "Never"),
        (Set(Weekday.allCases), "Every day"),
        (Weekday.workdays, "Weekdays"),
        (Weekday.weekend, "Weekends"),
        ([.sunday], "Every Sunday"),
        ([.monday, .wednesday], "Mon Wed"),
        ([.saturday, .monday, .friday], "Mon Fri Sat"),
    ]

    @Test("Editor text", arguments: editorCases)
    func editorText(days: Set<Weekday>, expected: String) {
        #expect(summary.text(for: days) == expected)
    }

    static let subtitleCases: [(String, Set<Weekday>, String)] = [
        ("Gym", Weekday.workdays, "Gym, weekdays"),
        ("Alarm", Set<Weekday>(), "Alarm"),
        ("Alarm", Set(Weekday.allCases), "Alarm, every day"),
        ("Alarm", Weekday.weekend, "Alarm, weekends"),
        ("Alarm", [.monday], "Alarm, every Monday"),
        ("Alarm", [.monday, .wednesday], "Alarm, Mon Wed"),
    ]

    @Test("List subtitle", arguments: subtitleCases)
    func subtitle(label: String, days: Set<Weekday>, expected: String) {
        #expect(summary.subtitle(label: label, days: days) == expected)
    }

    @Test("Days follow the locale's first weekday")
    func localeOrder() {
        let monFirst = RepeatSummary(calendar: TestCalendar.berlin(firstWeekday: 2))
        #expect(monFirst.text(for: [.sunday, .monday, .tuesday]) == "Mon Tue Sun")
        #expect(Weekday.ordered(for: TestCalendar.berlin(firstWeekday: 2)).first == .monday)
        #expect(Weekday.ordered(for: TestCalendar.berlin(firstWeekday: 1)).first == .sunday)
    }
}

@Suite("Next occurrence")
struct NextOccurrenceTests {
    let calendar = TestCalendar.berlin()
    var next: NextOccurrence { NextOccurrence(calendar: calendar) }

    @Test("Time already passed today")
    func passedToday() {
        let now = TestCalendar.date(2026, 12, 18, 8, 0)
        let date = next.date(for: AlarmTime(hour: 7, minute: 0), repeatDays: [], after: now)
        #expect(date == TestCalendar.date(2026, 12, 19, 7, 0))
    }

    @Test("Later today")
    func laterToday() {
        let now = TestCalendar.date(2026, 12, 18, 6, 0)
        let date = next.date(for: AlarmTime(hour: 7, minute: 0), repeatDays: [], after: now)
        #expect(date == TestCalendar.date(2026, 12, 18, 7, 0))
    }

    @Test("Weekly repeat: Friday → next Monday")
    func weekly() {
        let friday = TestCalendar.date(2026, 12, 18, 8, 0)
        let date = next.date(for: AlarmTime(hour: 7, minute: 0), repeatDays: [.monday], after: friday)
        #expect(date == TestCalendar.date(2026, 12, 21, 7, 0))
    }

    @Test("Weekdays after Friday's ring → Monday")
    func weekdaysAfterFriday() {
        let friday = TestCalendar.date(2026, 12, 18, 7, 0)
        let date = next.date(for: AlarmTime(hour: 7, minute: 0), repeatDays: Weekday.workdays, after: friday)
        #expect(date == TestCalendar.date(2026, 12, 21, 7, 0))
    }

    @Test("DST spring forward: 02:30 does not exist and rings at the next valid time")
    func dst() throws {
        let now = TestCalendar.date(2026, 3, 28, 23, 0)
        let date = try #require(next.date(for: AlarmTime(hour: 2, minute: 30), repeatDays: [], after: now))
        #expect(date > now)
        #expect(calendar.component(.day, from: date) == 29)
        #expect(calendar.component(.hour, from: date) == 3)
    }
}

@Suite("Model invariants")
struct ModelTests {
    @Test("Alarm round-trips through JSON")
    func codable() throws {
        let alarm = Alarm(
            time: AlarmTime(hour: 6, minute: 45), repeatDays: [.monday], label: "Gym",
            sound: .none, snooze: SnoozeSetting(isEnabled: false, minutes: 5)
        )
        let decoded = try JSONDecoder().decode(Alarm.self, from: JSONEncoder().encode(alarm))
        #expect(decoded == alarm)
    }

    @Test("Defaults match the stock app")
    func defaults() {
        let alarm = Alarm(time: AlarmTime(hour: 7, minute: 0))
        #expect(alarm.label == "Alarm")
        #expect(alarm.repeatDays.isEmpty)
        #expect(alarm.snooze == SnoozeSetting(isEnabled: true, minutes: 9))
        #expect(alarm.isEnabled)
    }

    @Test("Snooze minutes are clamped to 1…15")
    func snoozeClamp() {
        #expect(SnoozeSetting(minutes: 0).minutes == 1)
        #expect(SnoozeSetting(minutes: 99).minutes == 15)
    }

    @Test("Empty label displays as Alarm")
    func emptyLabel() {
        #expect(Alarm(time: AlarmTime(hour: 7, minute: 0), label: "  ").displayLabel == "Alarm")
    }
}

@Suite("Time formatting")
struct TimeFormatterTests {
    @Test("12-hour clock")
    func twelveHour() {
        let formatter = AlarmTimeFormatter(locale: Locale(identifier: "en_US"))
        #expect(formatter.parts(AlarmTime(hour: 6, minute: 5)) == ("6:05", "AM"))
        #expect(formatter.parts(AlarmTime(hour: 0, minute: 0)) == ("12:00", "AM"))
        #expect(formatter.parts(AlarmTime(hour: 22, minute: 15)) == ("10:15", "PM"))
    }

    @Test("24-hour clock")
    func twentyFourHour() {
        let formatter = AlarmTimeFormatter(locale: Locale(identifier: "de_DE"))
        #expect(formatter.parts(AlarmTime(hour: 6, minute: 5)) == ("06:05", nil))
    }
}
