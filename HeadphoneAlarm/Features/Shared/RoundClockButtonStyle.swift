import SwiftUI

/// The Clock app's round buttons (Start/Stop/Lap/Reset/Cancel): tinted fill, coloured title,
/// and a thin ring with a small gap around the circle.
struct RoundClockButtonStyle: ButtonStyle {
    enum Role {
        case start, stop, pause, neutral

        var color: Color {
            switch self {
            case .start: .green
            case .stop: .red
            case .pause: .orange
            case .neutral: .white
            }
        }
    }

    let role: Role
    var diameter: CGFloat = 84
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(role.color.opacity(isEnabled ? 1 : 0.5))
            .frame(width: diameter, height: diameter)
            .background(Circle().fill(role.color.opacity(role == .neutral ? 0.18 : 0.25)))
            .padding(3)
            .overlay(Circle().stroke(role.color.opacity(role == .neutral ? 0.18 : 0.25), lineWidth: 2))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
