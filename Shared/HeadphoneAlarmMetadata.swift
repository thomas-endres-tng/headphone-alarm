import AlarmKit

/// Metadata attached to every AlarmKit alarm; shared by the app and the widget extension.
nonisolated struct HeadphoneAlarmMetadata: AlarmMetadata {
    var label: String
}
