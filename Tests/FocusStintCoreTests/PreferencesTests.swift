import Foundation
import Testing
@testable import FocusStintCore

@MainActor
struct PreferencesTests {
    let defaults = UserDefaults(suiteName: "PreferencesTests-\(UUID().uuidString)")!
    let otherDefaults = UserDefaults(suiteName: "PreferencesTests-\(UUID().uuidString)")!
    let drive = FileManager.default.temporaryDirectory.appending(path: "PreferencesTests-\(UUID().uuidString)")
    var file: URL { drive.appending(path: "FocusStint/settings.json") }

    init() throws {
        try FileManager.default.createDirectory(at: drive, withIntermediateDirectories: true)
    }

    func make(_ defaults: UserDefaults? = nil) -> Preferences {
        Preferences(defaults: defaults ?? self.defaults, cloudFolder: drive.appending(path: "FocusStint"))
    }

    @Test func startsWithTheStandardValues() {
        let preferences = make()
        #expect(preferences.focusTimes == [25, 50, 90])
        #expect(preferences.appearance == .system)
    }

    @Test func remembersChanges() {
        let preferences = make()
        var changes = 0
        preferences.onAppearanceChange = { changes += 1 }
        preferences.setFocusTime(45, at: 1)
        preferences.setAppearance(.dark)
        #expect(changes == 1)

        let next = make()
        #expect(next.focusTimes == [25, 45, 90])
        #expect(next.appearance == .dark)
    }

    @Test func keepsFocusTimesInRange() {
        let preferences = make()
        preferences.setFocusTime(0, at: 0)
        preferences.setFocusTime(999, at: 2)
        #expect(preferences.focusTimes == [1, 50, 180])
    }

    @Test func resetsFocusTimes() {
        let preferences = make()
        preferences.setFocusTime(10, at: 0)
        preferences.resetFocusTimes()
        #expect(preferences.focusTimes == [25, 50, 90])
        #expect(make().focusTimes == [25, 50, 90])
    }

    @Test func ignoresUnusableSavedValues() {
        defaults.set([10], forKey: "focusTimes")
        defaults.set("purple", forKey: "appearance")
        let preferences = make()
        #expect(preferences.focusTimes == [25, 50, 90])
        #expect(preferences.appearance == .system)
    }

    @Test func sharesChangesWithAnotherMacAndTheLatestWins() async {
        let laptop = make(), desktop = make(otherDefaults)
        laptop.setFocusTime(45, at: 1)
        laptop.setAppearance(.dark)
        await laptop.sync()

        var changes = 0
        desktop.onAppearanceChange = { changes += 1 }
        await desktop.sync()
        #expect(desktop.focusTimes == [25, 45, 90])
        #expect(desktop.appearance == .dark)
        #expect(changes == 1)

        desktop.setFocusTime(60, at: 2)
        await desktop.sync()
        await laptop.sync()
        #expect(laptop.focusTimes == [25, 45, 60])
        #expect(make().focusTimes == [25, 45, 60])
        #expect(laptop.isInCloud == true)
    }

    @Test func aNewMacDoesNotOverwriteSharedSettings() async {
        let laptop = make()
        laptop.setAppearance(.light)
        await laptop.sync()

        let new = make(otherDefaults)
        await new.sync()
        await laptop.sync()
        #expect(new.appearance == .light)
        #expect(laptop.appearance == .light)
    }

    @Test func sharesSettingsFromBeforeTheyWereShared() async {
        defaults.set("light", forKey: "appearance")
        let old = make()
        await old.sync()
        #expect(old.appearance == .light)

        let other = make(otherDefaults)
        await other.sync()
        #expect(other.appearance == .light)
    }

    @Test func aChangeWinsEvenWhenTheOtherClockIsAhead() async throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let future = SettingsFile(
            focusTimes: [10, 20, 30], appearance: "dark", changedAt: Date().addingTimeInterval(3600))
        try JSONEncoder().encode(future).write(to: file)

        let preferences = make()
        await preferences.sync()
        #expect(preferences.focusTimes == [10, 20, 30])
        preferences.setFocusTime(15, at: 0)
        await preferences.sync()

        let other = make(otherDefaults)
        await other.sync()
        #expect(other.focusTimes == [15, 20, 30])
    }

    @Test func worksWithoutICloudDriveAndCatchesUpLater() async throws {
        try FileManager.default.removeItem(at: drive)
        let preferences = make()
        preferences.setAppearance(.dark)
        await preferences.sync()
        #expect(preferences.isInCloud == false)
        #expect(!FileManager.default.fileExists(atPath: drive.path))

        try FileManager.default.createDirectory(at: drive, withIntermediateDirectories: true)
        await preferences.sync()
        #expect(preferences.isInCloud == true)
        #expect(FileManager.default.fileExists(atPath: file.path))
    }

    @Test func replacesABrokenFileOnlyWithRealChoices() async throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: file)
        let preferences = make()
        await preferences.sync()
        #expect(try String(contentsOf: file, encoding: .utf8) == "broken")
        preferences.setAppearance(.dark)
        await preferences.sync()
        #expect(try JSONDecoder().decode(SettingsFile.self, from: Data(contentsOf: file)).appearance == "dark")
    }
}
