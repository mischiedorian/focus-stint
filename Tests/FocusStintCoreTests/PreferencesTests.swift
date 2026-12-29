import Foundation
import Testing
@testable import FocusStintCore

@MainActor
struct PreferencesTests {
    let defaults = UserDefaults(suiteName: "PreferencesTests-\(UUID().uuidString)")!

    @Test func startsWithTheStandardValues() {
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.focusTimes == [25, 50, 90])
        #expect(preferences.appearance == .system)
    }

    @Test func remembersChanges() {
        let preferences = Preferences(defaults: defaults)
        var changes = 0
        preferences.onAppearanceChange = { changes += 1 }
        preferences.setFocusTime(45, at: 1)
        preferences.setAppearance(.dark)
        #expect(changes == 1)

        let next = Preferences(defaults: defaults)
        #expect(next.focusTimes == [25, 45, 90])
        #expect(next.appearance == .dark)
    }

    @Test func keepsFocusTimesInRange() {
        let preferences = Preferences(defaults: defaults)
        preferences.setFocusTime(0, at: 0)
        preferences.setFocusTime(999, at: 2)
        #expect(preferences.focusTimes == [1, 50, 180])
    }

    @Test func resetsFocusTimes() {
        let preferences = Preferences(defaults: defaults)
        preferences.setFocusTime(10, at: 0)
        preferences.resetFocusTimes()
        #expect(preferences.focusTimes == [25, 50, 90])
        #expect(Preferences(defaults: defaults).focusTimes == [25, 50, 90])
    }

    @Test func ignoresUnusableSavedValues() {
        defaults.set([10], forKey: "focusTimes")
        defaults.set("purple", forKey: "appearance")
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.focusTimes == [25, 50, 90])
        #expect(preferences.appearance == .system)
    }
}
