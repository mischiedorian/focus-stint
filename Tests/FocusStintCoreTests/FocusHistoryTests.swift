import Foundation
import Testing
@testable import FocusStintCore

@MainActor
struct FocusHistoryTests {
    let root = FileManager.default.temporaryDirectory.appending(path: "FocusHistoryTests-\(UUID().uuidString)")
    let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Bucharest")!
        calendar.firstWeekday = 2
        return calendar
    }()

    init() throws {
        try FileManager.default.createDirectory(
            at: root.appending(path: "iCloud"), withIntermediateDirectories: true)
    }

    var cloudFolder: URL { root.appending(path: "iCloud/FocusStint") }

    func history(mac: String = "mac", cloud: URL? = nil) -> FocusHistory {
        FocusHistory(
            localFile: root.appending(path: "\(mac)/history.json"),
            cloudFolder: cloud ?? cloudFolder, calendar: calendar)
    }

    func date(_ day: String, _ time: String = "12:00") -> Date {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.date(from: "\(day) \(time)")!
    }

    @Test func addsUpTheTimeOfEachDay() {
        let history = history()
        history.add(1500, on: date("2026-12-28", "23:59"))
        history.add(600, on: date("2026-12-29", "00:01"))
        history.add(900, on: date("2026-12-29", "18:00"))
        #expect(history.seconds(on: date("2026-12-28")) == 1500)
        #expect(history.seconds(on: date("2026-12-29")) == 1500)
        #expect(history.seconds(from: date("2026-12-28"), through: date("2026-12-29")) == 3000)
        #expect(history.seconds(from: date("2026-12-29"), through: date("2026-12-31")) == 1500)
    }

    @Test func remembersTimeAfterARestart() {
        let first = history()
        first.add(90, on: date("2026-12-29"))
        #expect(history().seconds(on: date("2026-12-29")) == 90)

        first.add(30, on: date("2026-12-29"))
        #expect(history().seconds(on: date("2026-12-29")) == 90)
        first.save()
        #expect(history().seconds(on: date("2026-12-29")) == 120)
    }

    @Test func addsUpSeveralMacsWithoutCountingTwice() async {
        let laptop = history(mac: "laptop"), desktop = history(mac: "desktop")
        laptop.add(600, on: date("2026-12-29"))
        desktop.add(300, on: date("2026-12-29"))
        await laptop.sync()
        await desktop.sync()
        await laptop.sync()
        await laptop.sync()
        #expect(laptop.isInCloud == true)
        #expect(laptop.seconds(on: date("2026-12-29")) == 900)
        #expect(desktop.seconds(on: date("2026-12-29")) == 900)

        let relaunched = history(mac: "laptop")
        await relaunched.sync()
        #expect(relaunched.seconds(on: date("2026-12-29")) == 900)
    }

    @Test func worksWithoutICloudDriveAndCatchesUpLater() async throws {
        let history = history(cloud: root.appending(path: "missing/FocusStint"))
        history.add(120, on: date("2026-12-29"))
        await history.sync()
        #expect(history.isInCloud == false)
        #expect(history.seconds(on: date("2026-12-29")) == 120)
        #expect(!FileManager.default.fileExists(atPath: root.appending(path: "missing").path))

        try FileManager.default.createDirectory(
            at: root.appending(path: "missing"), withIntermediateDirectories: true)
        await history.sync()
        #expect(history.isInCloud == true)
        #expect(try FileManager.default.contentsOfDirectory(
            atPath: root.appending(path: "missing/FocusStint").path).count == 1)
    }

    @Test func keepsAFileItCannotRead() throws {
        let folder = root.appending(path: "mac")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("broken".utf8).write(to: folder.appending(path: "history.json"))
        history().add(60, on: date("2026-12-29"))
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(names.contains { $0.contains("unreadable") })
        #expect(history().seconds(on: date("2026-12-29")) == 60)
    }

    @Test func countsTheStreak() {
        let history = history()
        #expect(history.streak(endingOn: date("2026-12-29")) == 0)
        for day in ["2026-12-24", "2026-12-26", "2026-12-27", "2026-12-28"] { history.add(60, on: date(day)) }
        #expect(history.streak(endingOn: date("2026-12-29")) == 3)
        history.add(60, on: date("2026-12-29"))
        #expect(history.streak(endingOn: date("2026-12-29")) == 4)
        #expect(history.streak(endingOn: date("2026-12-31")) == 0)
    }

    @Test func sessionReportsOnlyTimeAwakeAndFocused() {
        let session = PomodoroSession(
            defaults: UserDefaults(suiteName: "FocusHistoryTests-\(UUID().uuidString)")!, now: date("2026-12-29"))
        var focused = 0.0
        session.onFocused = { seconds, _ in focused += seconds }
        let start = date("2026-12-29")
        func tick(_ range: ClosedRange<Int>) {
            for second in range { session.tick(at: start.addingTimeInterval(Double(second))) }
        }
        session.setFocusMinutes(5)
        session.setBreakMinutes(5)
        session.start(at: start)
        tick(1...60)
        #expect(focused == 60)
        // Asleep for two minutes.
        tick(180...200)
        #expect(focused == 80)
        // Focus ends at 300 seconds, and the break doesn't count.
        tick(201...400)
        #expect(focused == 180)
        session.extendFocus(at: start.addingTimeInterval(400))
        tick(401...430)
        session.cancel()
        tick(431...500)
        #expect(focused == 210)
    }

    @Test func heatmapEndsTodayAndStartsWeeksOnTheFirstWeekday() {
        // A Tuesday.
        let weeks = HeatmapWeek.weeks(53, endingOn: date("2026-12-29"), calendar: calendar)
        #expect(weeks.count == 53)
        #expect(weeks.last?.id == date("2026-12-28", "00:00"))
        #expect(weeks.last?.days.compactMap { $0 }.count == 2)
        #expect(weeks.first?.id == date("2025-12-29", "00:00"))
        #expect(weeks.dropLast().allSatisfy { $0.days.allSatisfy { $0 != nil } })
        let all = weeks.flatMap(\.days).compactMap { $0 }
        #expect(Set(all.map(calendar.dayKey)).count == 366)
        // Every month from January to December, and not the two days of last December.
        #expect(weeks.filter(\.showsMonth).count == 12)
    }

    @Test(arguments: [(59, "0 min"), (2700, "45 min"), (7200, "2 h"), (6000, "1 h 40 min")])
    func writesHoursAndMinutes(seconds: Int, text: String) {
        #expect(focusText(seconds: seconds) == text)
    }
}
