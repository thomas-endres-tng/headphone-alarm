import AlarmCore
import SwiftUI

private enum Strings {
    static let title = "Alarms"
    static let empty = "No Alarms"
    static let permissionDenied = "Alarms are turned off for Headphone Alarm. Allow alarms in Settings so they can ring."
    static let openSettings = "Open Settings"
    static let keepAliveWarning = "Audio could not be activated. Alarms may ring without headphone sound."
    static let keepRunningHint = "Keep Headphone Alarm in the App Switcher — if you swipe it away, alarms still appear but cannot play through your headphones."
}

struct AlarmListView: View {
    let root: CompositionRoot
    @State private var editing: EditorTarget?
    @State private var showsSettings = false
    @Environment(\.editMode) private var editMode

    private enum EditorTarget: Identifiable {
        case add
        case edit(Alarm)
        var id: String {
            switch self {
            case .add: "add"
            case .edit(let alarm): alarm.id.uuidString
            }
        }
    }

    private var model: AlarmListModel { root.list }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(Strings.title)
                .toolbar { toolbar }
                .overlay { if model.isEmpty { emptyState } }
        }
        .task { openInitialScreen() }
        .sheet(item: $editing) { target in
            AlarmEditorView(model: root.makeEditor(for: alarm(for: target)))
        }
        .sheet(isPresented: $showsSettings) {
            SettingsView(model: root.settingsModel, diagnostics: root.diagnostics)
        }
    }

    private var content: some View {
        List {
            banners
            ForEach(model.rows) { row in
                AlarmRowView(row: row, isOn: enabledBinding(for: row))
                .contentShape(Rectangle())
                .onTapGesture { root.alarms.alarm(withID: row.id).map { editing = .edit($0) } }
            }
            .onDelete { model.delete(at: $0) }
            if !model.isEmpty {
                Text(Strings.keepRunningHint)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
    }

    @ViewBuilder
    private var banners: some View {
        if model.showsPermissionBanner {
            BannerView(systemImage: "alarm.waves.left.and.right", text: Strings.permissionDenied) {
                Button(Strings.openSettings) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
            }
        }
        if let message = model.schedulingErrorMessage {
            BannerView(systemImage: "exclamationmark.triangle.fill", text: message) { EmptyView() }
                .accessibilityIdentifier("schedulingError")
        }
        if model.showsKeepAliveWarning {
            BannerView(systemImage: "exclamationmark.triangle.fill", text: Strings.keepAliveWarning) { EmptyView() }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarLeading) {
            if !model.isEmpty { EditButton() }
            Button { showsSettings = true } label: { Image(systemName: "gearshape") }
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("settingsButton")
        }
        ToolbarItem(placement: .topBarTrailing) {
            Button { editing = .add } label: { Image(systemName: "plus") }
                .accessibilityLabel("Add Alarm")
                .accessibilityIdentifier("addAlarm")
        }
    }

    private var emptyState: some View {
        Text(Strings.empty)
            .font(.title2)
            .foregroundStyle(.secondary)
    }

    private func openInitialScreen() {
        let first = root.alarms.sortedAlarms.first
        switch root.initialScreen {
        case .editor: editing = first.map(EditorTarget.edit) ?? .add
        case .settings: showsSettings = true
        case .ringing, .timerRinging, nil: break
        }
    }

    private func enabledBinding(for row: AlarmListModel.Row) -> Binding<Bool> {
        let model = model
        return Binding(
            get: { row.isEnabled },
            set: { isOn in Task { await model.setEnabled(row.id, isOn) } }
        )
    }

    private func alarm(for target: EditorTarget) -> Alarm? {
        if case .edit(let alarm) = target { return alarm }
        return nil
    }
}

struct AlarmRowView: View {
    let row: AlarmListModel.Row
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(row.time)
                        .font(.system(size: 54, weight: .light))
                    if let period = row.period {
                        Text(period).font(.system(size: 32, weight: .light))
                    }
                }
                Text(row.subtitle)
                    .font(.subheadline)
            }
            .foregroundStyle(row.isEnabled ? .primary : .secondary)
            Spacer()
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(.green)
                .accessibilityIdentifier("toggle-\(row.time)")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("alarm-\(row.time)")
    }
}

struct BannerView<Action: View>: View {
    let systemImage: String
    let text: String
    @ViewBuilder let action: Action

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(text, systemImage: systemImage)
                .font(.subheadline)
            action
        }
        .padding()
        .background(.orange.opacity(0.15), in: .rect(cornerRadius: 12))
        .listRowSeparator(.hidden)
    }
}
