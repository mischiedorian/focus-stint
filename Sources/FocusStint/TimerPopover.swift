import FocusStintCore
import SwiftUI

/// The panel under the menu bar icon: set up a session, or see the running one.
struct TimerPopover: View {
    let session: PomodoroSession
    let doNotDisturb: DoNotDisturb
    let focusShortcut: FocusShortcut
    let history: FocusHistory
    let preferences: Preferences
    let showStatistics: () -> Void
    let showSettings: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            if session.phase == .idle {
                SetupView(
                    session: session, focusTimes: preferences.focusTimes,
                    doNotDisturb: doNotDisturb, focusShortcut: focusShortcut)
            } else {
                RunningView(session: session)
            }
            Divider()
            HStack {
                Text("Today: \(focusText(seconds: history.seconds(on: Date())))")
                    .monospacedDigit()
                Spacer()
                Button("Statistics", action: showStatistics)
                    .buttonStyle(PanelButtonStyle())
            }
            HStack {
                Button("Quit FocusStint") { NSApp.terminate(nil) }
                Spacer()
                Button("Settings…", action: showSettings)
                    .keyboardShortcut(",")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 280)
    }
}

private struct SetupView: View {
    let session: PomodoroSession
    let focusTimes: [Int]
    let doNotDisturb: DoNotDisturb
    let focusShortcut: FocusShortcut

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(spacing: 8) {
                MinutesRow(
                    title: "Focus", value: session.focusMinutes, step: 5,
                    range: PomodoroSession.focusRange, onChange: session.setFocusMinutes)
                HStack(spacing: 8) {
                    ForEach(focusTimes.indices, id: \.self) { index in
                        Button { session.setFocusMinutes(focusTimes[index]) } label: {
                            Text("\(focusTimes[index]) min").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(PanelButtonStyle(isSelected: focusTimes[index] == session.focusMinutes))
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

            Button("Start focus") { session.start() }
                .buttonStyle(MainButtonStyle())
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
                Text("Stop").frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(PanelButtonStyle())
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

    var body: some View {
        HStack(spacing: 8) {
            Text(title).font(.headline)
            Spacer()
            MinutesField(title: title, value: value, range: range, onChange: onChange)
            Text("min").foregroundStyle(.secondary)
            Stepper(title, value: Binding(get: { value }, set: { onChange($0) }), in: range, step: step)
                .labelsHidden()
        }
    }
}
