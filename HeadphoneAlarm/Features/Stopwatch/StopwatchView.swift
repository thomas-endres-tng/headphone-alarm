import AlarmCore
import SwiftUI

struct StopwatchView: View {
    let model: StopwatchModel
    @State private var page = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !model.isRunning)) { context in
            VStack(spacing: 0) {
                TabView(selection: $page) {
                    Text(model.elapsedText(at: context.date))
                        .font(.system(size: 88, weight: .thin))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                        .padding(.horizontal)
                        .accessibilityIdentifier("stopwatchTime")
                        .tag(0)
                    AnalogStopwatchFace(elapsed: model.elapsed(at: context.date), digital: model.elapsedText(at: context.date))
                        .padding(24)
                        .tag(1)
                }
                .tabViewStyle(.page(indexDisplayMode: .always))
                .frame(height: 380)

                buttons
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)

                laps(at: context.date)
            }
        }
    }

    private var buttons: some View {
        HStack {
            Button(model.secondaryTitle) { model.secondaryTapped() }
                .buttonStyle(RoundClockButtonStyle(role: .neutral))
                .disabled(!model.isSecondaryEnabled)
                .accessibilityIdentifier("stopwatchSecondary")
            Spacer()
            Button(model.primaryTitle) { model.primaryTapped() }
                .buttonStyle(RoundClockButtonStyle(role: model.isRunning ? .stop : .start))
                .accessibilityIdentifier("stopwatchPrimary")
        }
    }

    private func laps(at date: Date) -> some View {
        List(model.lapRows(at: date)) { lap in
            HStack {
                Text(lap.title)
                Spacer()
                Text(lap.time).monospacedDigit()
            }
            .foregroundStyle(color(for: lap.highlight))
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
    }

    private func color(for highlight: StopwatchModel.LapHighlight) -> Color {
        switch highlight {
        case .none: .primary
        case .fastest: .green
        case .slowest: .red
        }
    }
}

/// The analog page: 60-second dial with an orange seconds hand and a 30-minute sub-dial.
private struct AnalogStopwatchFace: View {
    let elapsed: TimeInterval
    let digital: String

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            ZStack {
                Canvas { context, canvasSize in
                    drawDial(in: &context, size: canvasSize)
                }
                Text(digital)
                    .font(.system(size: size * 0.07))
                    .monospacedDigit()
                    .offset(y: size * 0.2)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func drawDial(in context: inout GraphicsContext, size: CGSize) {
        let radius = min(size.width, size.height) / 2
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        for tick in 0..<240 {
            let isMajor = tick % 20 == 0
            let isMid = tick % 4 == 0
            let length = radius * (isMajor ? 0.07 : isMid ? 0.05 : 0.03)
            let angle = Angle.degrees(Double(tick) * 1.5 - 90)
            var path = Path()
            path.move(to: point(center, radius * 0.98, angle))
            path.addLine(to: point(center, radius * 0.98 - length, angle))
            context.stroke(path, with: .color(isMajor ? .white : .gray), lineWidth: isMajor ? 2 : 1)
        }
        for number in stride(from: 5, through: 60, by: 5) {
            let angle = Angle.degrees(Double(number) * 6 - 90)
            context.draw(Text("\(number)").font(.system(size: radius * 0.11)), at: point(center, radius * 0.78, angle))
        }
        let subCenter = CGPoint(x: center.x, y: center.y - radius * 0.38)
        context.stroke(Path(ellipseIn: CGRect(x: subCenter.x - radius * 0.2, y: subCenter.y - radius * 0.2, width: radius * 0.4, height: radius * 0.4)), with: .color(.gray), lineWidth: 1)
        hand(&context, from: subCenter, length: radius * 0.18, angle: .degrees(elapsed / 60 / 30 * 360 - 90), color: .orange, width: 2)
        hand(&context, from: center, length: radius * 0.95, angle: .degrees(elapsed.truncatingRemainder(dividingBy: 60) * 6 - 90), color: .orange, width: 2)
        context.fill(Path(ellipseIn: CGRect(x: center.x - 4, y: center.y - 4, width: 8, height: 8)), with: .color(.orange))
    }

    private func hand(_ context: inout GraphicsContext, from origin: CGPoint, length: CGFloat, angle: Angle, color: Color, width: CGFloat) {
        var path = Path()
        path.move(to: origin)
        path.addLine(to: point(origin, length, angle))
        context.stroke(path, with: .color(color), lineWidth: width)
    }

    private func point(_ center: CGPoint, _ radius: CGFloat, _ angle: Angle) -> CGPoint {
        CGPoint(x: center.x + cos(angle.radians) * radius, y: center.y + sin(angle.radians) * radius)
    }
}
