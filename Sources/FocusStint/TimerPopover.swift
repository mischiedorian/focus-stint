import FocusStintCore
import SwiftUI

/// The panel under the menu bar icon: set up a session, or see the running one.
struct TimerPopover: View {
    let session: PomodoroSession
    let doNotDisturb: DoNotDisturb
    let focusShortcut: FocusShortcut
    let history: FocusHistory
    let showStatistics: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            if session.phase == .idle {
                SetupView(session: session, doNotDisturb: doNotDisturb, focusShortcut: focusShortcut)
            } else {
                RunningView(session: session)
            }
            Divider()
            HStack {
                Text("Today: \(focusText(seconds: history.seconds(on: Date())))")
                    .monospacedDigit()
                Spacer()
                Button("Statistics", action: showStatistics)
            }
            Button("Quit FocusStint") { NSApp.terminate(nil) }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
        .frame(width: 280)
    }
}

private struct SetupView: View {
    let session: PomodoroSession
    let doNotDisturb: DoNotDisturb
    let focusShortcut: FocusShortcut
    private let presets = [25, 50, 90]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 8) {
                MinutesRow(
                    title: "Focus", value: session.focusMinutes, step: 5,
                    range: PomodoroSession.focusRange, onChange: session.setFocusMinutes)
                HStack(spacing: 8) {
                    ForEach(presets, id: \.self) { minutes in
                        Button { session.setFocusMinutes(minutes) } label: {
                            Text("\(minutes) min").frame(maxWidth: .infinity)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                MinutesRow(
                    title: "Break", value: session.breakMinutes, step: 1,
                    range: PomodoroSession.breakRange, onChange: session.setBreakMinutes)
                Text("Recommended: \(session.recommendedBreakMinutes) min for \(session.focusMinutes) min of focus")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            DoNotDisturbRow(doNotDisturb: doNotDisturb, focusShortcut: focusShortcut)

            Button { session.start() } label: {
                Text("Start focus").frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(.tomato)
            .keyboardShortcut(.defaultAction)
        }
    }
}

private struct DoNotDisturbRow: View {
    let doNotDisturb: DoNotDisturb
    let focusShortcut: FocusShortcut

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Do Not Disturb during focus", isOn: Binding(
                get: { doNotDisturb.isEnabled }, set: { setEnabled($0) }))
                .toggleStyle(.checkbox)

            if doNotDisturb.isEnabled {
                if focusShortcut.isInstalled == false {
                    HStack {
                        Text("Needs a shortcut, added once.")
                        Spacer()
                        Button("Add…") { focusShortcut.install() }
                            .controlSize(.small)
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } else if doNotDisturb.hasFailed {
                    Text("It couldn't be turned on last time.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func setEnabled(_ enabled: Bool) {
        doNotDisturb.setEnabled(enabled)
        guard enabled else { return }
        Task {
            await focusShortcut.refresh()
            if focusShortcut.isInstalled == false { focusShortcut.install() }
        }
    }
}

private struct RunningView: View {
    let session: PomodoroSession

    var body: some View {
        VStack(spacing: 12) {
            Text(session.remainingText)
                .font(.system(size: 52, weight: .light, design: .rounded))
                .monospacedDigit()
            if let endsAt = session.endsAt {
                Text("\(session.breakMinutes) min break at \(endsAt, format: .dateTime.hour().minute())")
                    .foregroundStyle(.secondary)
            }
            Button { session.cancel() } label: {
                Text("Stop").frame(maxWidth: .infinity)
            }
            .controlSize(.large)
        }
    }
}

/// A label, an editable number of minutes and a stepper.
private struct MinutesRow: View {
    let title: String
    let value: Int
    let step: Int
    let range: ClosedRange<Int>
    let onChange: (Int) -> Void

    @State private var text = ""
    @FocusState private var isEditing: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(.headline)
            Spacer()
            TextField(title, text: $text)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 48)
                .focused($isEditing)
            Text("min").foregroundStyle(.secondary)
            Stepper(title, value: Binding(get: { value }, set: { onChange($0) }), in: range, step: step)
                .labelsHidden()
        }
        .onAppear { text = String(value) }
        // Applied while typing, so clicking Start never uses an outdated number.
        .onChange(of: text) {
            guard let typed = Int(text) else { return }
            onChange(min(max(typed, range.lowerBound), range.upperBound))
            if !range.contains(typed) { text = String(min(max(typed, range.lowerBound), range.upperBound)) }
        }
        .onChange(of: value) {
            if Int(text) != value { text = String(value) }
        }
        .onChange(of: isEditing) {
            if !isEditing { text = String(value) }
        }
    }
}
