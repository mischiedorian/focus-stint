import Foundation
import Testing
@testable import FocusStintCore

@MainActor
struct PomodoroSessionTests {
    let start = Date(timeIntervalSinceReferenceDate: 0)
    let defaults: UserDefaults

    init() {
        let suite = "FocusStintTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
    }

    func makeSession() -> PomodoroSession {
        PomodoroSession(defaults: defaults, now: start)
    }

    func minutes(_ value: Double) -> Date {
        start.addingTimeInterval(value * 60)
    }

    @Test(arguments: [(1, 1), (25, 5), (50, 10), (90, 18), (180, 36)])
    func recommendsOneFifthOfFocus(focus: Int, expected: Int) {
        #expect(PomodoroSession.recommendedBreak(forFocus: focus) == expected)
    }

    @Test func changingFocusUpdatesBreakButBreakCanBeOverridden() {
        let session = makeSession()
        session.setFocusMinutes(25)
        #expect(session.breakMinutes == 5)
        session.setBreakMinutes(7)
        #expect(session.breakMinutes == 7)
        #expect(session.focusMinutes == 25)
    }

    @Test func outOfRangeValuesAreClamped() {
        let session = makeSession()
        session.setFocusMinutes(0)
        #expect(session.focusMinutes == 1)
        session.setFocusMinutes(999)
        #expect(session.focusMinutes == 180)
    }

    @Test func settingsAreRemembered() {
        let session = makeSession()
        session.setFocusMinutes(40)
        session.setBreakMinutes(12)
        session.setExtensionMinutes(15)

        let next = makeSession()
        #expect(next.focusMinutes == 40)
        #expect(next.breakMinutes == 12)
        #expect(next.extensionMinutes == 15)
    }

    @Test func focusThenBreakThenIdle() {
        let session = makeSession()
        var finishedBreaks = 0
        session.onBreakFinished = { finishedBreaks += 1 }

        session.start(at: start)
        #expect(session.remainingText == "50:00")

        session.tick(at: minutes(49.5))
        #expect(session.remainingText == "0:30")
        #expect(!session.isOnBreak)

        session.tick(at: minutes(50))
        #expect(session.isOnBreak)
        #expect(session.remainingText == "10:00")
        #expect(session.breakFractionLeft == 1)

        session.tick(at: minutes(55))
        #expect(session.breakFractionLeft == 0.5)

        session.tick(at: minutes(60))
        #expect(session.phase == .idle)
        #expect(finishedBreaks == 1)
    }

    @Test func skippingTheBreakDoesNotCountAsFinished() {
        let session = makeSession()
        var finishedBreaks = 0
        session.onBreakFinished = { finishedBreaks += 1 }

        session.start(at: start)
        session.tick(at: minutes(50))
        session.cancel()
        #expect(session.phase == .idle)
        #expect(finishedBreaks == 0)
    }

    @Test func extendingGivesMoreFocusThenAFullBreak() {
        let session = makeSession()
        session.setExtensionMinutes(15)
        session.start(at: start)
        session.tick(at: minutes(50))

        session.extendFocus(at: minutes(52))
        #expect(session.phase == .focus(endsAt: minutes(67)))

        session.tick(at: minutes(67))
        #expect(session.phase == .onBreak(endsAt: minutes(77)))
    }

    @Test func extendingOnlyWorksDuringABreak() {
        let session = makeSession()
        session.extendFocus(at: start)
        #expect(session.phase == .idle)

        session.start(at: start)
        session.extendFocus(at: minutes(1))
        #expect(session.phase == .focus(endsAt: minutes(50)))
    }

    @Test func sleepingPartOfTheBreakCountsAsRest() {
        let session = makeSession()
        session.start(at: start)
        session.tick(at: minutes(54))
        #expect(session.remainingText == "6:00")
    }

    @Test func sleepingPastTheWholeBreakReturnsToIdle() {
        let session = makeSession()
        var finishedBreaks = 0
        session.onBreakFinished = { finishedBreaks += 1 }

        session.start(at: start)
        session.tick(at: minutes(120))
        #expect(session.phase == .idle)
        #expect(finishedBreaks == 0)
    }
}
