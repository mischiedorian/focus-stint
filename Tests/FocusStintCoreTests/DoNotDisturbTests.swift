import Foundation
import Testing
@testable import FocusStintCore

@MainActor
struct DoNotDisturbTests {
    /// Stands in for the shortcut: keeps the active Focus and records the requests.
    actor FakeSystem {
        struct Failure: Error {}
        private(set) var requests: [String] = []
        private(set) var focus: String
        private let isBroken: Bool
        private let canSetByName: Bool

        init(focus: String = "", isBroken: Bool = false, canSetByName: Bool = true) {
            self.focus = focus
            self.isBroken = isBroken
            self.canSetByName = canSetByName
        }

        func change(to focus: String) { self.focus = focus }

        func send(_ request: String) throws -> String {
            requests.append(request)
            if isBroken { throw Failure() }
            if request == "on" { focus = "Do Not Disturb" }
            if request == "off" { focus = "" }
            if request.hasPrefix("set:") {
                guard canSetByName else { throw Failure() }
                focus = String(request.dropFirst(4))
            }
            return focus
        }
    }

    let defaults = UserDefaults(suiteName: "DoNotDisturbTests-\(UUID().uuidString)")!

    func make(_ system: FakeSystem, enabled: Bool = true) -> DoNotDisturb {
        let dnd = DoNotDisturb(defaults: defaults) { try await system.send($0) }
        if enabled { dnd.setEnabled(true) }
        return dnd
    }

    /// Starts focusing and waits until Do Not Disturb has been handled.
    func startFocus(_ dnd: DoNotDisturb) async {
        dnd.update(isFocusing: true)
        while dnd.isChanging { await Task.yield() }
    }

    @Test func isOffByDefaultAndThenDoesNothing() async {
        let system = FakeSystem()
        let dnd = make(system, enabled: false)
        #expect(!dnd.isEnabled)
        await startFocus(dnd)
        await dnd.finish()
        #expect(await system.requests == [])
    }

    @Test(arguments: ["", "Personal", "Do Not Disturb"])
    func turnsOnForFocusThenBringsBackWhatWasOn(before: String) async {
        let system = FakeSystem(focus: before)
        let dnd = make(system)
        await startFocus(dnd)
        #expect(await system.focus == "Do Not Disturb")
        #expect(dnd.needsCleanup)

        await dnd.finish()
        #expect(await system.focus == before)
        #expect(!dnd.needsCleanup)
        #expect(!dnd.hasFailed)
    }

    @Test func aQuickStartAndStopStillRestores() async {
        let system = FakeSystem(focus: "Personal")
        let dnd = make(system)
        dnd.update(isFocusing: true)
        dnd.update(isFocusing: false)
        await dnd.finish()
        #expect(await system.focus == "Personal")
    }

    @Test(arguments: ["", "Driving"])
    func keepsAFocusChangedDuringTheSession(changed: String) async {
        let system = FakeSystem(focus: "Personal")
        let dnd = make(system)
        await startFocus(dnd)
        await system.change(to: changed)
        await dnd.finish()
        #expect(await system.focus == changed)
    }

    @Test func turnsOffWhenTheOldFocusCannotBeRestored() async {
        let system = FakeSystem(focus: "Deleted", canSetByName: false)
        let dnd = make(system)
        await startFocus(dnd)
        await dnd.finish()
        #expect(await system.focus == "")
    }

    @Test func reportsFailure() async {
        let dnd = make(FakeSystem(isBroken: true))
        await startFocus(dnd)
        #expect(dnd.hasFailed)
        #expect(!dnd.needsCleanup)
    }

    @Test func restoresAfterACrash() async {
        let system = FakeSystem(focus: "Personal")
        await startFocus(make(system))

        let relaunched = make(system)
        #expect(relaunched.needsCleanup)
        await relaunched.finish()
        #expect(await system.focus == "Personal")
    }
}
