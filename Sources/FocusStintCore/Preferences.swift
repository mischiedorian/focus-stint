import Foundation
import Observation

/// What the user chose in the settings window. Kept on this Mac and shared with their
/// other Macs through iCloud Drive, where the latest change wins.
@MainActor
@Observable
public final class Preferences {
    public enum Appearance: String, CaseIterable, Sendable {
        case system, light, dark
    }

    public static let standardFocusTimes = [25, 50, 90]

    /// The minutes on the three focus buttons in the panel.
    public private(set) var focusTimes: [Int]
    public private(set) var appearance: Appearance
    /// Whether the last attempt to reach iCloud Drive worked. Unknown (nil) until then.
    public private(set) var isInCloud: Bool?

    /// Called when the appearance changes, here or on another Mac.
    @ObservationIgnored public var onAppearanceChange: (() -> Void)?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let cloud: CloudSettings
    /// When the settings were last changed on any Mac. Nil if they never were.
    @ObservationIgnored private var changedAt: Date?

    public init(defaults: UserDefaults = .standard, cloudFolder: URL) {
        self.defaults = defaults
        cloud = CloudSettings(folder: cloudFolder)

        let times = defaults.array(forKey: "focusTimes") as? [Int]
        let look = defaults.string(forKey: "appearance")
        focusTimes = Self.usable(times)
        appearance = look.flatMap(Appearance.init) ?? .system
        changedAt = defaults.object(forKey: "settingsChangedAt") as? Date
        // Settings from before they were shared: older than any other change.
        if changedAt == nil, times != nil || look != nil { changedAt = .distantPast }
    }

    public func setFocusTime(_ minutes: Int, at index: Int) {
        let minutes = minutes.clamped(to: PomodoroSession.focusRange)
        guard minutes != focusTimes[index] else { return }
        focusTimes[index] = minutes
        didChange()
    }

    public func resetFocusTimes() {
        guard focusTimes != Self.standardFocusTimes else { return }
        focusTimes = Self.standardFocusTimes
        didChange()
    }

    public func setAppearance(_ appearance: Appearance) {
        guard appearance != self.appearance else { return }
        self.appearance = appearance
        didChange()
        onAppearanceChange?()
    }

    /// Takes over newer settings from iCloud Drive, or puts newer ones from this Mac there.
    public func sync() async {
        let own = changedAt.map {
            SettingsFile(focusTimes: focusTimes, appearance: appearance.rawValue, changedAt: $0)
        }
        do {
            let latest = try await cloud.exchange(own)
            isInCloud = true
            // The user may have changed something here in the meantime.
            if let latest, latest.changedAt > changedAt ?? .distantPast || changedAt == nil { apply(latest) }
        } catch {
            isInCloud = false
        }
    }

    private func didChange() {
        // Later than the last change even when the other Mac's clock is ahead.
        changedAt = max(Date(), (changedAt ?? .distantPast).addingTimeInterval(0.001))
        save()
        Task { await sync() }
    }

    private func apply(_ file: SettingsFile) {
        let oldAppearance = appearance
        focusTimes = Self.usable(file.focusTimes)
        appearance = Appearance(rawValue: file.appearance) ?? .system
        changedAt = file.changedAt
        save()
        if appearance != oldAppearance { onAppearanceChange?() }
    }

    private func save() {
        defaults.set(focusTimes, forKey: "focusTimes")
        defaults.set(appearance.rawValue, forKey: "appearance")
        defaults.set(changedAt, forKey: "settingsChangedAt")
    }

    private static func usable(_ focusTimes: [Int]?) -> [Int] {
        guard let focusTimes, focusTimes.count == standardFocusTimes.count else { return standardFocusTimes }
        return focusTimes.map { $0.clamped(to: PomodoroSession.focusRange) }
    }
}

/// The settings as stored in iCloud Drive.
struct SettingsFile: Codable, Equatable, Sendable {
    static let name = "settings.json"

    var focusTimes: [Int]
    var appearance: String
    var changedAt: Date
}

/// Works in the background, because reading a file that isn't on this Mac yet waits for
/// its download.
actor CloudSettings {
    private let folder: URL

    init(folder: URL) { self.folder = folder }

    /// Returns the newer of this Mac's settings and those in iCloud Drive, which are
    /// replaced when this Mac's are newer.
    func exchange(_ own: SettingsFile?) throws -> SettingsFile? {
        try FileManager.default.createCloudFolder(at: folder)
        let url = folder.appending(path: SettingsFile.name)

        var stored: SettingsFile?
        if FileManager.default.fileExists(atPath: url.path) {
            // A file that can't be read right now may be newer, so this stops here. One
            // without usable settings gets replaced.
            let data = try Data(contentsOf: url)
            stored = try? JSONDecoder().decode(SettingsFile.self, from: data)
        }
        guard let own else { return stored }
        if let stored, stored.changedAt >= own.changedAt { return stored }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(own).write(to: url, options: .atomic)
        return own
    }
}

extension FileManager {
    /// Creates the app's folder in iCloud Drive. Without iCloud Drive its own folder
    /// doesn't exist, and this fails rather than creating a fake one.
    func createCloudFolder(at url: URL) throws {
        guard fileExists(atPath: url.deletingLastPathComponent().path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        try createDirectory(at: url, withIntermediateDirectories: true)
    }
}
