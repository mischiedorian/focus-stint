import Foundation
import Observation

/// Turns Do Not Disturb on while focusing, and afterwards brings back the Focus that
/// was on before, such as Personal or Work, or none.
///
/// If the Focus was changed by something else in the meantime, that change is kept.
@MainActor
@Observable
public final class DoNotDisturb {
    /// Asks the system for a change: "on" or "off" for Do Not Disturb, "set:<name>" for
    /// another Focus, or "current" for no change. Returns the name of the Focus that is
    /// on afterwards, or "" for none.
    public typealias Switch = @Sendable (String) async throws -> String

    public private(set) var isEnabled: Bool
    /// The last attempt to turn it on did not work.
    public private(set) var hasFailed = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let send: Switch
    @ObservationIgnored private var isFocusing = false
    @ObservationIgnored private var lastChange: Task<Void, Never>?
    @ObservationIgnored private var changesInProgress = 0

    public init(defaults: UserDefaults = .standard, send: @escaping Switch) {
        self.defaults = defaults
        self.send = send
        isEnabled = defaults.bool(forKey: "doNotDisturbEnabled")
        // Left on by a crash or a forced quit.
        if isOn { change(to: false) }
    }

    public func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        hasFailed = false
        defaults.set(enabled, forKey: "doNotDisturbEnabled")
    }

    /// Safe to call on every tick: only acts when focus starts or ends.
    public func update(isFocusing: Bool) {
        guard isFocusing != self.isFocusing else { return }
        self.isFocusing = isFocusing
        if !isFocusing || isEnabled { change(to: isFocusing) }
    }

    /// Whether quitting now would leave Do Not Disturb on.
    public var needsCleanup: Bool { isOn || isChanging }

    var isChanging: Bool { changesInProgress > 0 }

    /// Turns Do Not Disturb off if needed, and returns when that is done.
    public func finish() async {
        update(isFocusing: false)
        await lastChange?.value
    }

    private var isOn: Bool { replacement != nil }

    /// What was switched: the Focus before, and the name of Do Not Disturb in the user's
    /// language. Remembered on disk so it can be undone after a crash.
    private var replacement: (before: String, during: String)? {
        get {
            guard let names = defaults.stringArray(forKey: "replacedFocus"), names.count == 2 else { return nil }
            return (names[0], names[1])
        }
        set { defaults.set(newValue.map { [$0.before, $0.during] }, forKey: "replacedFocus") }
    }

    /// Changes run one after another, so a quick start and stop can't overlap.
    private func change(to on: Bool) {
        let previous = lastChange
        changesInProgress += 1
        lastChange = Task {
            await previous?.value
            await apply(on)
            changesInProgress -= 1
        }
    }

    private func apply(_ on: Bool) async {
        if on {
            do {
                let before = try await send("current")
                let during = try await send("on")
                hasFailed = during.isEmpty
                if !hasFailed { replacement = (before, during) }
            } catch {
                hasFailed = true
            }
        } else if let replacement, (try? await restore(replacement)) != nil {
            self.replacement = nil
        }
    }

    private func restore(_ replacement: (before: String, during: String)) async throws {
        guard replacement.before != replacement.during,
              try await send("current") == replacement.during else { return }
        // Fails when that Focus was deleted in the meantime.
        if !replacement.before.isEmpty,
           (try? await send("set:\(replacement.before)")) == replacement.before { return }
        _ = try await send("off")
    }
}
