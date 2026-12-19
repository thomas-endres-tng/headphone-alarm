import ActivityKit
import AlarmKit
import SwiftUI
import WidgetKit

@main
struct HeadphoneAlarmWidgetBundle: WidgetBundle {
    var body: some Widget {
        AlarmLiveActivity()
    }
}

/// Lock Screen / Dynamic Island presentation for running timers and snoozed alarms.
/// (While ringing in headphones the app shows a notification instead: an AlarmKit Live Activity
/// keeps the audio session and silences the headphones — device log 2026-12-19.)
struct AlarmLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: AlarmAttributes<HeadphoneAlarmMetadata>.self) { context in
            HStack {
                VStack(alignment: .leading) {
                    Text(context.attributes.metadata?.label ?? "Alarm").font(.headline)
                    Text(subtitle(for: context.attributes, state: context.state)).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                CountdownText(state: context.state).font(.system(size: 40, weight: .light))
            }
            .padding()
            .foregroundStyle(.orange)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.metadata?.label ?? "Alarm", systemImage: "alarm")
                }
                DynamicIslandExpandedRegion(.trailing) {
                    CountdownText(state: context.state).font(.title2)
                }
            } compactLeading: {
                Image(systemName: "alarm").foregroundStyle(.orange)
            } compactTrailing: {
                CountdownText(state: context.state).foregroundStyle(.orange).frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "alarm").foregroundStyle(.orange)
            }
        }
    }
}

private func subtitle(for attributes: AlarmAttributes<HeadphoneAlarmMetadata>, state: AlarmPresentationState) -> LocalizedStringResource {
    switch state.mode {
    case .paused: attributes.presentation.paused?.title ?? "Paused"
    default: attributes.presentation.countdown?.title ?? "Snoozing"
    }
}

private struct CountdownText: View {
    let state: AlarmPresentationState

    var body: some View {
        switch state.mode {
        case .countdown(let countdown):
            Text(timerInterval: Date.now...countdown.fireDate, countsDown: true)
                .monospacedDigit()
        case .alert(let alert):
            Text(String(format: "%d:%02d", alert.time.hour, alert.time.minute))
        case .paused:
            Image(systemName: "pause.fill")
        @unknown default:
            EmptyView()
        }
    }
}
