import FocusStintCore
import SwiftUI

struct SettingsView: View {
    let preferences: Preferences

    var body: some View {
        Form {
            Section {
                HStack(spacing: 6) {
                    Text("Focus times")
                    Spacer()
                    ForEach(preferences.focusTimes.indices, id: \.self) { index in
                        MinutesField(
                            title: "Focus time \(index + 1)", value: preferences.focusTimes[index],
                            range: PomodoroSession.focusRange,
                            onChange: { preferences.setFocusTime($0, at: index) })
                    }
                    Text("min").foregroundStyle(.secondary)
                }
            } footer: {
                HStack {
                    Text("The three buttons in the panel.").foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset", action: preferences.resetFocusTimes)
                        .disabled(preferences.focusTimes == Preferences.standardFocusTimes)
                }
            }

            Section {
                Picker("Appearance", selection: Binding(
                    get: { preferences.appearance }, set: { preferences.setAppearance($0) })) {
                    Text("System").tag(Preferences.Appearance.system)
                    Text("Light").tag(Preferences.Appearance.light)
                    Text("Dark").tag(Preferences.Appearance.dark)
                }
                .pickerStyle(.segmented)
            } footer: {
                VStack(alignment: .leading, spacing: 16) {
                    Text("The break screen is always dark.")
                    if preferences.isInCloud == false {
                        Label(
                            "iCloud Drive can't be reached. Your settings are saved on this Mac.",
                            systemImage: "exclamationmark.icloud")
                    } else {
                        Label("Shared with your other Macs through iCloud Drive.", systemImage: "icloud")
                    }
                }
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
        .frame(width: 420)
        .fixedSize()
    }
}
