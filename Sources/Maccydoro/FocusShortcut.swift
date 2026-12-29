import AppKit
import Observation

/// The bundled shortcut that switches Do Not Disturb, which macOS lets apps do only
/// through Shortcuts. The user adds it once; after that it runs in the background.
@MainActor
@Observable
final class FocusShortcut {
    nonisolated private static let name = "Maccydoro Focus Switch"

    /// Unknown (nil) until the first check.
    private(set) var isInstalled: Bool?

    func refresh() async {
        guard let list = try? await Self.shortcuts(["list"]) else { return }
        isInstalled = list.split(separator: "\n").contains { $0 == Self.name }
    }

    /// Opens the shortcut, and macOS asks the user to add it.
    func install() {
        guard let url = Bundle.main.url(forResource: Self.name, withExtension: "shortcut") else { return }
        NSWorkspace.shared.open(url)
    }

    /// The requests are described in scripts/make-dnd-shortcut.py.
    nonisolated static func run(_ request: String) async throws -> String {
        let reply = try await shortcuts(["run", name], input: request)
        guard reply.hasPrefix("focus:") else { throw Failure() }
        return reply.dropFirst("focus:".count).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private struct Failure: Error {}

    nonisolated private static func shortcuts(_ arguments: [String], input: String = "") async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global().async {
                continuation.resume(with: Result {
                    let process = Process()
                    let stdin = Pipe(), stdout = Pipe()
                    process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
                    process.arguments = arguments
                    process.standardInput = stdin
                    process.standardOutput = stdout
                    process.standardError = FileHandle.nullDevice
                    try process.run()
                    // Never let a stuck shortcut keep the app from quitting.
                    let timeout = DispatchWorkItem { process.terminate() }
                    DispatchQueue.global().asyncAfter(deadline: .now() + 15, execute: timeout)
                    defer { timeout.cancel() }

                    try stdin.fileHandleForWriting.write(contentsOf: Data(input.utf8))
                    try stdin.fileHandleForWriting.close()
                    let data = try stdout.fileHandleForReading.readToEnd() ?? Data()
                    process.waitUntilExit()
                    guard process.terminationStatus == 0 else { throw Failure() }
                    return String(decoding: data, as: UTF8.self)
                        .trimmingCharacters(in: .whitespacesAndNewlines)
                })
            }
        }
    }
}
