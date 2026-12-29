import FocusStintCore
import SwiftUI

extension Color {
    static let tomato = Color(red: 0.96, green: 0.42, blue: 0.33)
}

/// The highlighted timer shown over the darkened screen.
struct BreakView: View {
    let session: PomodoroSession

    var body: some View {
        VStack(spacing: 44) {
            Text("Time for a break")
                .font(.system(size: 34, weight: .semibold, design: .rounded))

            ZStack {
                Circle()
                    .stroke(.white.opacity(0.12), lineWidth: 10)
                Circle()
                    .trim(from: 0, to: session.breakFractionLeft)
                    .stroke(Color.tomato, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: session.breakFractionLeft)
                Text(session.remainingText)
                    .font(.system(size: 84, weight: .light, design: .rounded))
                    .monospacedDigit()
            }
            .frame(width: 320, height: 320)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Break time left")
            .accessibilityValue(session.remainingText)

            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Button { session.setExtensionMinutes(session.extensionMinutes - 5) } label: {
                        Image(systemName: "minus").frame(width: 16, height: 20)
                    }
                    .disabled(session.extensionMinutes <= PomodoroSession.extensionRange.lowerBound)
                    .accessibilityLabel("Fewer extra minutes")

                    Button { session.extendFocus() } label: {
                        Text("Work \(session.extensionMinutes) more min")
                            .monospacedDigit()
                            .frame(width: 170, height: 20)
                    }

                    Button { session.setExtensionMinutes(session.extensionMinutes + 5) } label: {
                        Image(systemName: "plus").frame(width: 16, height: 20)
                    }
                    .disabled(session.extensionMinutes >= PomodoroSession.extensionRange.upperBound)
                    .accessibilityLabel("More extra minutes")
                }

                Button { session.cancel() } label: {
                    Text("Skip break").frame(width: 170, height: 20)
                }
            }
            .buttonStyle(BreakButtonStyle())
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct BreakButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        StyledButton(configuration: configuration)
    }

    private struct StyledButton: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var isEnabled
        @State private var isHovered = false

        var body: some View {
            configuration.label
                .font(.system(size: 16, weight: .medium, design: .rounded))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.white.opacity(fill), in: Capsule())
                .contentShape(Capsule())
                .opacity(isEnabled ? 1 : 0.35)
                .onHover { isHovered = $0 }
        }

        private var fill: Double {
            if configuration.isPressed { return 0.32 }
            return isHovered && isEnabled ? 0.24 : 0.14
        }
    }
}
