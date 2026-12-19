import AlarmCore
import SwiftUI

private enum Strings {
    static let title = "Settings"
    static let done = "Done"
    static let devicesHeader = "Alarm Devices"
    static let anyHeadphones = "Any Headphones"
    static let connected = "Connected"
    static let forget = "Forget"
    static let devicesFooter = "Alarms and timers play only on a checked device — and only if it is the device iOS is currently playing on. Tick as many as you like, e.g. your headphones and the iPhone Speaker as backup. Devices appear here after they have been connected once while the app was running; switch the active one in Control Center."
    static let currentHeader = "Right Now"
    static let currentOutput = "Alarms would play on"
    static let noOutput = "No selected device"
    static let testSound = "Play Test Sound"
    static let volumeHeader = "Alarm Volume"
    static let volumeFooter = "Volume for all alarms and timers, independent of your current volume. If your volume is lower (e.g. for falling asleep), it is raised when the alarm rings and set back afterwards."
    static let fallbackHeader = "No Selected Device Connected"
    static let fallbackFooter = "What happens when an alarm or timer goes off and the active device is not checked above. Unchecked devices never play a sound."
    static let aboutHeader = "Good to Know"
    static let aboutText = "Keep Headphone Alarm in the App Switcher. If you swipe it away, alarms and timers still show up on the Lock Screen but cannot play a sound."
}

struct SettingsView: View {
    let model: SettingsModel
    let diagnostics: DiagnosticsModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                devicesSection
                volumeSection
                currentSection
                fallbackSection
                Section(Strings.aboutHeader) {
                    Text(Strings.aboutText).font(.footnote).foregroundStyle(.secondary)
                }
                #if DEBUG
                DiagnosticsSection(model: diagnostics)
                #endif
            }
            .onAppear {
                model.refresh()
                diagnostics.refresh()
            }
            .navigationTitle(Strings.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(Strings.done) { dismiss() }.bold()
                }
            }
        }
    }

    private var devicesSection: some View {
        Section {
            CheckRow(title: Strings.anyHeadphones, systemImage: "headphones", isChecked: model.isAnyHeadphonesSelected) {
                model.toggleAnyHeadphones()
            }
            .accessibilityIdentifier("anyHeadphones")
            ForEach(model.devices) { row in
                CheckRow(
                    title: row.name,
                    subtitle: row.isConnected ? Strings.connected : nil,
                    systemImage: icon(for: row.kind),
                    isChecked: row.isSelected
                ) {
                    model.toggle(row.id)
                }
                .accessibilityIdentifier("device-\(row.id)")
                .swipeActions {
                    if row.canForget {
                        Button(Strings.forget, role: .destructive) { model.forget(row.id) }
                    }
                }
            }
        } header: {
            Text(Strings.devicesHeader)
        } footer: {
            Text(Strings.devicesFooter)
        }
    }

    private var volumeSection: some View {
        Section {
            HStack(spacing: 12) {
                Image(systemName: "speaker.fill").foregroundStyle(.secondary)
                Slider(
                    value: Binding(get: { model.alarmVolume }, set: { model.setAlarmVolume($0) }),
                    in: AlarmVolume.range
                ) { editing in
                    if !editing { model.previewVolume() }
                }
                .accessibilityLabel(Strings.volumeHeader)
                .accessibilityValue(model.alarmVolumeText)
                .accessibilityIdentifier("alarmVolume")
                Image(systemName: "speaker.wave.3.fill").foregroundStyle(.secondary)
                Text(model.alarmVolumeText)
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .frame(minWidth: 48, alignment: .trailing)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text(Strings.volumeHeader)
        } footer: {
            Text(Strings.volumeFooter)
        }
    }

    private var currentSection: some View {
        Section(Strings.currentHeader) {
            LabeledContent(Strings.currentOutput, value: model.currentAlarmOutputName ?? Strings.noOutput)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("currentOutput")
            Button(Strings.testSound) { model.playTestSound() }
                .accessibilityIdentifier("testSound")
            if let message = model.testSoundMessage {
                Text(message).font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("testSoundMessage")
            }
        }
    }

    private var fallbackSection: some View {
        Section {
            ForEach(NoHeadphonesFallback.allCases, id: \.self) { fallback in
                CheckRow(title: fallback.displayName, systemImage: icon(for: fallback), isChecked: model.fallback == fallback) {
                    model.setFallback(fallback)
                }
                .accessibilityIdentifier("fallback-\(fallback.rawValue)")
            }
        } header: {
            Text(Strings.fallbackHeader)
        } footer: {
            Text(Strings.fallbackFooter)
        }
    }

    private func icon(for fallback: NoHeadphonesFallback) -> String {
        switch fallback {
        case .vibrateOnly: "iphone.radiowaves.left.and.right"
        case .doNothing: "moon.zzz"
        }
    }

    private func icon(for kind: OutputKind) -> String {
        switch kind {
        case .wiredHeadphones, .usbAudio, .lineOut: "cable.connector"
        case .bluetoothLE, .bluetoothHFP, .bluetoothA2DP: "wave.3.right"
        case .builtInSpeaker, .builtInReceiver: "iphone"
        case .airPlay: "airplay.audio"
        case .carPlay: "car"
        case .hdmi: "tv"
        case .other: "speaker.wave.2"
        }
    }
}

private struct CheckRow: View {
    let title: String
    var subtitle: String?
    let systemImage: String
    let isChecked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Label {
                    VStack(alignment: .leading) {
                        Text(title).foregroundStyle(.primary)
                        if let subtitle {
                            Text(subtitle).font(.caption).foregroundStyle(.green)
                        }
                    }
                } icon: {
                    Image(systemName: systemImage).foregroundStyle(.tint)
                }
                Spacer()
                if isChecked {
                    Image(systemName: "checkmark").foregroundStyle(.tint)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }
}

#if DEBUG
/// Debug builds only: what the app currently sees (design.md D2 of ring-reliability-diagnostics).
private struct DiagnosticsSection: View {
    let model: DiagnosticsModel

    var body: some View {
        Section {
            ForEach(model.lines) { line in
                VStack(alignment: .leading, spacing: 2) {
                    Text(line.title).font(.caption).foregroundStyle(.secondary)
                    Text(line.value).font(.footnote.monospaced()).textSelection(.enabled)
                }
            }
            Button("Refresh") { model.refresh() }
            DisclosureGroup("Recent events") {
                Text(Log.recentEvents(40).reversed().joined(separator: "\n"))
                    .font(.caption2.monospaced())
                    .textSelection(.enabled)
            }
        } header: {
            Text("Diagnostics (debug build)")
        }
    }
}
#endif
