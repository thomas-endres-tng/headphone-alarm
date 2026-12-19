import AlarmCore
import SwiftUI

private enum Strings {
    static let cancel = "Cancel"
    static let save = "Save"
    static let repeatTitle = "Repeat"
    static let label = "Label"
    static let sound = "Sound"
    static let snooze = "Snooze"
    static let snoozeDuration = "Snooze Duration"
    static let delete = "Delete Alarm"
    static func minutes(_ value: Int) -> String { "\(value) min" }
}

struct AlarmEditorView: View {
    @Bindable var model: AlarmEditorModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    DatePicker("", selection: $model.timeAsDate, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                }
                .listRowBackground(Color.clear)

                Section {
                    NavigationLink {
                        RepeatPickerView(model: model)
                    } label: {
                        LabeledContent(Strings.repeatTitle, value: model.repeatText)
                    }
                    .accessibilityIdentifier("repeatRow")
                    LabeledContent(Strings.label) {
                        TextField(Alarm.Defaults.label, text: $model.label)
                            .multilineTextAlignment(.trailing)
                            .accessibilityIdentifier("labelField")
                    }
                    NavigationLink {
                        SoundPickerView(title: Strings.sound, selection: model.sound, onSelect: model.select, onDisappear: model.stopPreview)
                    } label: {
                        LabeledContent(Strings.sound, value: model.sound.displayName)
                    }
                    .accessibilityIdentifier("soundRow")
                    Toggle(Strings.snooze, isOn: $model.snooze.isEnabled)
                        .tint(.green)
                    if model.snooze.isEnabled {
                        Picker(Strings.snoozeDuration, selection: $model.snooze.minutes) {
                            ForEach(SnoozeSetting.allowedMinutes, id: \.self) { Text(Strings.minutes($0)).tag($0) }
                        }
                        .pickerStyle(.navigationLink)
                    }
                }

                if model.mode == .edit {
                    Section {
                        Button(Strings.delete, role: .destructive) {
                            model.delete()
                            dismiss()
                        }
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("deleteAlarm")
                    }
                }
            }
            .navigationTitle(model.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(Strings.cancel) {
                        model.stopPreview()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.save) {
                        Task {
                            await model.save()
                            dismiss()
                        }
                    }
                    .bold()
                    .accessibilityIdentifier("saveAlarm")
                }
            }
        }
    }
}

struct RepeatPickerView: View {
    let model: AlarmEditorModel

    var body: some View {
        List(model.orderedWeekdays, id: \.self) { day in
            Button {
                model.toggle(day)
            } label: {
                HStack {
                    Text(model.pickerTitle(for: day)).foregroundStyle(.primary)
                    Spacer()
                    if model.repeatDays.contains(day) {
                        Image(systemName: "checkmark").foregroundStyle(.tint)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .navigationTitle(Strings.repeatTitle)
    }
}

struct SoundPickerView: View {
    let title: String
    let selection: AlarmSound
    let onSelect: (AlarmSound) -> Void
    let onDisappear: () -> Void

    private static let footer = "Sounds — including previews — play only on devices checked in Settings › Alarm Devices. Otherwise previews are silent."

    var body: some View {
        List {
            Section {
                ForEach(Tone.allCases, id: \.self) { tone in
                    row(.tone(tone))
                }
            } header: {
                Text("Ringtones")
            } footer: {
                Text(Self.footer)
            }
            Section { row(.none) }
        }
        .navigationTitle(title)
        .onDisappear(perform: onDisappear)
    }

    private func row(_ sound: AlarmSound) -> some View {
        Button {
            onSelect(sound)
        } label: {
            HStack {
                Image(systemName: "checkmark")
                    .foregroundStyle(.tint)
                    .opacity(selection == sound ? 1 : 0)
                Text(sound.displayName).foregroundStyle(.primary)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
