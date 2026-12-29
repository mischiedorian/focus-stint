import Foundation
import Observation

/// What the user chose in the settings window.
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

    /// Called when the appearance changes.
    @ObservationIgnored public var onAppearanceChange: (() -> Void)?

    @ObservationIgnored private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = defaults.string(forKey: "appearance").flatMap(Appearance.init) ?? .system
        let saved = defaults.array(forKey: "focusTimes") as? [Int]
        focusTimes = saved?.count == Self.standardFocusTimes.count
            ? saved!.map { $0.clamped(to: PomodoroSession.focusRange) }
            : Self.standardFocusTimes
    }

    public func setFocusTime(_ minutes: Int, at index: Int) {
        focusTimes[index] = minutes.clamped(to: PomodoroSession.focusRange)
        defaults.set(focusTimes, forKey: "focusTimes")
    }

    public func resetFocusTimes() {
        focusTimes = Self.standardFocusTimes
        defaults.removeObject(forKey: "focusTimes")
    }

    public func setAppearance(_ appearance: Appearance) {
        self.appearance = appearance
        defaults.set(appearance.rawValue, forKey: "appearance")
        onAppearanceChange?()
    }
}
