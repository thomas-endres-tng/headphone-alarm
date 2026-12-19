import AlarmCore
import SwiftUI

private enum Strings {
    static let title = "Timers"
    static let cancel = "Cancel"
    static let start = "Start"
    static let label = "Label"
    static let labelPlaceholder = "Timer"
    static let whenTimerEnds = "When Timer Ends"
    static let recents = "Recents"
    static let delete = "Delete"
    static let hours = "hours"
    static let minutes = "min"
    static let seconds = "sec"
}

struct TimersView: View {
    @Bindable var model: TimersModel

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 0.25)) { context in
                List {
                    if model.hasActiveTimers {
                        Section {
                            ForEach(model.activeRows(at: context.date)) { row in
                                ActiveTimerRow(row: row) { model.togglePause(row.id) }
                                    .swipeActions {
                                        Button(Strings.delete, role: .destructive) { model.cancel(row.id) }
                                    }
                            }
                        }
                    }
                    pickerSection
                    optionsSection
                    recentsSection
                }
            }
            .navigationTitle(Strings.title)
        }
    }

    private var pickerSection: some View {
        Section {
            HStack(spacing: 0) {
                wheel(Strings.hours, range: 0..<24, value: $model.duration.hours)
                wheel(Strings.minutes, range: 0..<60, value: $model.duration.minutes)
                wheel(Strings.seconds, range: 0..<60, value: $model.duration.seconds)
            }
            .frame(height: 200)
            HStack {
                Button(Strings.cancel) { model.cancelLatest() }
                    .buttonStyle(RoundClockButtonStyle(role: .neutral))
                    .disabled(!model.canCancel)
                    .accessibilityIdentifier("cancelTimer")
                Spacer()
                Button(Strings.start) { Task { await model.start() } }
                    .buttonStyle(RoundClockButtonStyle(role: .start))
                    .disabled(!model.canStart)
                    .accessibilityIdentifier("startTimer")
            }
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    private var optionsSection: some View {
        Section {
            LabeledContent(Strings.label) {
                TextField(Strings.labelPlaceholder, text: $model.label)
                    .multilineTextAlignment(.trailing)
            }
            NavigationLink {
                SoundPickerView(title: Strings.whenTimerEnds, selection: model.sound, onSelect: model.select, onDisappear: model.stopPreview)
            } label: {
                LabeledContent(Strings.whenTimerEnds, value: model.sound.displayName)
            }
        }
    }

    @ViewBuilder
    private var recentsSection: some View {
        if !model.recentRows.isEmpty {
            Section(Strings.recents) {
                ForEach(model.recentRows) { row in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(row.duration).font(.system(size: 44, weight: .light)).monospacedDigit()
                            Text(row.label).font(.subheadline).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { Task { await model.startRecent(row.id) } } label: {
                            Image(systemName: "play.fill")
                                .font(.title3)
                                .foregroundStyle(.green)
                                .frame(width: 52, height: 52)
                                .background(Circle().fill(.green.opacity(0.25)))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Start \(row.label)")
                    }
                    .swipeActions {
                        Button(Strings.delete, role: .destructive) { model.deleteRecent(row.id) }
                    }
                }
            }
        }
    }

    private func wheel(_ unit: String, range: Range<Int>, value: Binding<Int>) -> some View {
        HStack(spacing: 2) {
            Picker(unit, selection: value) {
                ForEach(range, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.wheel)
            .labelsHidden()
            .frame(width: 56)
            .clipped()
            Text(unit)
                .font(.headline)
                .frame(width: 48, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct ActiveTimerRow: View {
    let row: TimersModel.ActiveRow
    let onToggle: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(row.remaining)
                    .font(.system(size: 54, weight: .light))
                    .monospacedDigit()
                Text(row.label).font(.subheadline)
            }
            Spacer()
            Button(action: onToggle) {
                ZStack {
                    Circle().stroke(color.opacity(0.25), lineWidth: 4)
                    Circle()
                        .trim(from: 0, to: row.progress)
                        .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: row.isRunning ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .foregroundStyle(color)
                }
                .frame(width: 52, height: 52)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(row.isRunning ? "Pause" : "Resume")
        }
    }

    private var color: Color { row.isRunning ? .orange : .green }
}
