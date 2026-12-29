import Foundation
import Observation

/// How long the user focused on each day, on this Mac and on their other Macs.
///
/// Every Mac writes only its own file, so two Macs can never overwrite each other's
/// time. The file is kept on this Mac first and then copied to a folder in iCloud Drive,
/// where the files of the other Macs are read from.
@MainActor
@Observable
public final class FocusHistory {
    /// Whether the last attempt to reach iCloud Drive worked. Unknown (nil) until then.
    public private(set) var isInCloud: Bool?

    private var thisMac: [String: Double]
    private var otherMacs: [String: Int] = [:]

    @ObservationIgnored private let id: String
    @ObservationIgnored private let localFile: URL
    @ObservationIgnored private let cloud: CloudFolder
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var unsavedSeconds = 0.0

    public init(localFile: URL, cloudFolder: URL, calendar: Calendar = .focusDays) {
        self.localFile = localFile
        self.calendar = calendar
        cloud = CloudFolder(url: cloudFolder)

        if let saved = try? HistoryFile(contentsOf: localFile) {
            id = saved.id
            thisMac = saved.days.mapValues { Double($0.focusSeconds) }
        } else {
            // Never overwrite a file that can't be read.
            let unreadable = localFile.appendingPathExtension("unreadable-\(Int(Date().timeIntervalSince1970))")
            try? FileManager.default.moveItem(at: localFile, to: unreadable)
            id = UUID().uuidString
            thisMac = [:]
        }
    }

    // MARK: Recording

    /// Adds focus time to the day of the given date. Saved on this Mac once a minute.
    public func add(_ seconds: TimeInterval, on date: Date) {
        thisMac[calendar.dayKey(for: date), default: 0] += seconds
        unsavedSeconds += seconds
        if unsavedSeconds >= 60 { save() }
    }

    /// Saves on this Mac right away.
    public func save() {
        guard unsavedSeconds > 0 else { return }
        do {
            try FileManager.default.createDirectory(
                at: localFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            try file.write(to: localFile)
            unsavedSeconds = 0
        } catch {
            // Kept in memory and tried again with the next minute.
        }
    }

    /// Copies this Mac's time to iCloud Drive and reads the time of the other Macs.
    public func sync() async {
        save()
        do {
            otherMacs = try await cloud.exchange(file)
            isInCloud = true
        } catch {
            isInCloud = false
        }
    }

    // MARK: Reading

    public func seconds(on date: Date) -> Int {
        let key = calendar.dayKey(for: date)
        return Int(thisMac[key] ?? 0) + (otherMacs[key] ?? 0)
    }

    public func seconds(from first: Date, through last: Date) -> Int {
        let range = calendar.dayKey(for: first)...calendar.dayKey(for: last)
        return Int(thisMac.filter { range.contains($0.key) }.values.reduce(0, +))
            + otherMacs.filter { range.contains($0.key) }.values.reduce(0, +)
    }

    /// Days in a row with at least a minute of focus. Today counts once it has some, but
    /// doesn't break the streak before that.
    public func streak(endingOn today: Date) -> Int {
        var day = today
        if seconds(on: day) < 60 { day = calendar.day(-1, from: day) }
        var count = 0
        while seconds(on: day) >= 60 {
            count += 1
            day = calendar.day(-1, from: day)
        }
        return count
    }

    private var file: HistoryFile {
        HistoryFile(id: id, days: thisMac.mapValues { .init(focusSeconds: Int($0)) })
    }
}

/// One Mac's focus time, as stored on disk.
struct HistoryFile: Codable, Equatable, Sendable {
    struct Day: Codable, Equatable, Sendable {
        var focusSeconds: Int
    }

    var id: String
    /// By day, as "2026-12-29".
    var days: [String: Day]

    init(id: String, days: [String: Day]) {
        self.id = id
        self.days = days
    }

    init(contentsOf url: URL) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(contentsOf: url))
    }

    func write(to url: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}

/// The app's folder in iCloud Drive. Works in the background, because reading a file that
/// isn't on this Mac yet waits for its download.
actor CloudFolder {
    private let url: URL
    private var lastWritten: HistoryFile?
    private var others: [String: HistoryFile] = [:]

    init(url: URL) { self.url = url }

    /// Writes this Mac's file and returns the seconds per day of all other Macs.
    func exchange(_ own: HistoryFile) throws -> [String: Int] {
        let files = FileManager.default
        // Without iCloud Drive its folder doesn't exist. Don't create a fake one.
        guard files.fileExists(atPath: url.deletingLastPathComponent().path) else {
            throw CocoaError(.fileNoSuchFile)
        }
        try files.createDirectory(at: url, withIntermediateDirectories: true)

        let ownName = "\(own.id).json"
        if own != lastWritten, !own.days.isEmpty {
            try own.write(to: url.appending(path: ownName))
            lastWritten = own
        }

        let names = try files.contentsOfDirectory(atPath: url.path)
            .filter { $0.hasSuffix(".json") && $0 != ownName }
        others = others.filter { names.contains($0.key) }
        for name in names {
            // Keep the last known version when a file can't be read right now.
            if let file = try? HistoryFile(contentsOf: url.appending(path: name)), file.id != own.id {
                others[name] = file
            }
        }
        return others.values.reduce(into: [:]) { total, file in
            for (day, value) in file.days { total[day, default: 0] += value.focusSeconds }
        }
    }
}
