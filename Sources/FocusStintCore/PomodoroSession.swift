import Foundation
import Observation

/// The pomodoro state machine: idle -> focus -> break -> idle.
///
/// Time is tracked as end dates rather than by counting ticks, so late ticks or a
/// sleeping Mac never make the timer drift.
@MainActor
@Observable
public final class PomodoroSession {
    public enum Phase: Equatable, Sendable {
        case idle
        case focus(endsAt: Date)
        case onBreak(endsAt: Date)
    }

    public static let focusRange = 1...180
    public static let breakRange = 1...60
    public static let extensionRange = 5...60

    public private(set) var phase: Phase = .idle
    public private(set) var focusMinutes: Int
    public private(set) var breakMinutes: Int
    public private(set) var extensionMinutes: Int
    private var now: Date

    /// Called after every tick or phase change.
    @ObservationIgnored public var onUpdate: (() -> Void)?
    /// Called with the seconds just focused and the time they ended, on every tick.
    @ObservationIgnored public var onFocused: ((TimeInterval, Date) -> Void)?
    /// Called when a break runs to its end, but not when it is skipped.
    @ObservationIgnored public var onBreakFinished: (() -> Void)?

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let secondsPerMinute: TimeInterval

    public init(
        defaults: UserDefaults = .standard,
        secondsPerMinute: TimeInterval = 60,
        now: Date = Date()
    ) {
        self.defaults = defaults
        self.secondsPerMinute = secondsPerMinute
        self.now = now

        let focus = Self.stored("focusMinutes", in: defaults, range: Self.focusRange) ?? 50
        focusMinutes = focus
        breakMinutes = Self.stored("breakMinutes", in: defaults, range: Self.breakRange)
            ?? Self.recommendedBreak(forFocus: focus)
        extensionMinutes = Self.stored("extensionMinutes", in: defaults, range: Self.extensionRange) ?? 5
    }

    // MARK: Settings

    /// One fifth of the focus time: 25 -> 5, 50 -> 10, 90 -> 18.
    public static func recommendedBreak(forFocus minutes: Int) -> Int {
        (Int((Double(minutes) / 5).rounded())).clamped(to: breakRange)
    }

    public var recommendedBreakMinutes: Int {
        Self.recommendedBreak(forFocus: focusMinutes)
    }

    /// Changing the focus time also resets the break to the recommendation.
    public func setFocusMinutes(_ minutes: Int) {
        let minutes = minutes.clamped(to: Self.focusRange)
        guard minutes != focusMinutes else { return }
        focusMinutes = minutes
        defaults.set(minutes, forKey: "focusMinutes")
        setBreakMinutes(recommendedBreakMinutes)
    }

    public func setBreakMinutes(_ minutes: Int) {
        breakMinutes = minutes.clamped(to: Self.breakRange)
        defaults.set(breakMinutes, forKey: "breakMinutes")
    }

    public func setExtensionMinutes(_ minutes: Int) {
        extensionMinutes = minutes.clamped(to: Self.extensionRange)
        defaults.set(extensionMinutes, forKey: "extensionMinutes")
    }

    // MARK: Actions

    public func start(at date: Date = Date()) {
        guard phase == .idle else { return }
        beginFocus(minutes: focusMinutes, at: date)
    }

    /// Stops the focus session, or skips the break.
    public func cancel() {
        guard phase != .idle else { return }
        phase = .idle
        onUpdate?()
    }

    /// Leaves the break for more focus time. The full break follows afterwards.
    public func extendFocus(at date: Date = Date()) {
        guard case .onBreak = phase else { return }
        beginFocus(minutes: extensionMinutes, at: date)
    }

    public func tick(at date: Date = Date()) {
        if case .focus(let end) = phase { reportFocus(from: now, to: min(date, end)) }
        now = date
        let wasOnBreak = isOnBreak

        // The break counts from when focus ended, so time spent asleep counts as rest.
        if case .focus(let end) = phase, date >= end {
            phase = .onBreak(endsAt: end.addingTimeInterval(breakLength))
        }
        if case .onBreak(let end) = phase, date >= end {
            phase = .idle
            if wasOnBreak { onBreakFinished?() }
        }
        onUpdate?()
    }

    // MARK: Derived values

    public var isOnBreak: Bool {
        if case .onBreak = phase { return true }
        return false
    }

    public var endsAt: Date? {
        switch phase {
        case .idle: nil
        case .focus(let end), .onBreak(let end): end
        }
    }

    public var remainingSeconds: Int {
        guard let endsAt else { return 0 }
        return max(0, Int(endsAt.timeIntervalSince(now).rounded(.up)))
    }

    /// Time left as "m:ss".
    public var remainingText: String {
        String(format: "%d:%02d", remainingSeconds / 60, remainingSeconds % 60)
    }

    /// Share of the break still left, from 1 down to 0.
    public var breakFractionLeft: Double {
        guard isOnBreak else { return 0 }
        return min(1, Double(remainingSeconds) / breakLength)
    }

    // MARK: Private

    /// Ticks come several times a second. A long gap means the Mac was asleep, which is
    /// not focus time.
    private func reportFocus(from start: Date, to end: Date) {
        let seconds = end.timeIntervalSince(start)
        if seconds > 0, seconds <= 10 { onFocused?(seconds, end) }
    }

    private var breakLength: TimeInterval { Double(breakMinutes) * secondsPerMinute }

    private func beginFocus(minutes: Int, at date: Date) {
        now = date
        phase = .focus(endsAt: date.addingTimeInterval(Double(minutes) * secondsPerMinute))
        onUpdate?()
    }

    private static func stored(_ key: String, in defaults: UserDefaults, range: ClosedRange<Int>) -> Int? {
        (defaults.object(forKey: key) as? Int)?.clamped(to: range)
    }
}

extension Int {
    func clamped(to range: ClosedRange<Int>) -> Int {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
