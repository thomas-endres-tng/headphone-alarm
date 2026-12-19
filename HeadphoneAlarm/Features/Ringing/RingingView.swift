import AlarmCore
import SwiftUI

/// In-app counterpart of the system alarm/timer alert, shown while the app is in the foreground.
struct RingingView: View {
    let ring: RingController

    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            Text(Date.now, format: .dateTime.hour().minute())
                .font(.system(size: 88, weight: .thin))
            Text(ring.ringingInfo?.label ?? Alarm.Defaults.label)
                .font(.title2)
            Label(statusText, systemImage: statusIcon)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            if ring.state.ringing?.request.canSnooze == true {
                Button(ring.ringingInfo?.kind.secondaryActionTitle ?? RingKind.alarm.secondaryActionTitle) { ring.snooze() }
                    .font(.title2.weight(.semibold))
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(.orange, in: .capsule)
                    .foregroundStyle(.black)
            }
            Button("Stop") { ring.stop() }
                .font(.title2.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 64)
                .background(.white.opacity(0.15), in: .capsule)
                .foregroundStyle(.white)
                .accessibilityIdentifier("stopAlarm")
        }
        .padding(32)
        .background(.black)
    }

    private var statusText: String {
        switch ring.ringingOutcome {
        case .playTone(_, let output): "Playing on \(output.displayName)"
        case .vibrate: "No selected device – vibrating"
        case .silent, nil: "No selected device – silent"
        }
    }

    private var statusIcon: String {
        if case .playTone(_, let output) = ring.ringingOutcome {
            return output.isHeadphone ? "headphones" : "speaker.wave.3"
        }
        return "iphone.radiowaves.left.and.right"
    }
}
