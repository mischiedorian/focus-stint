import AppKit
import FocusStintCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private let session = PomodoroSession(secondsPerMinute: AppDelegate.secondsPerMinute)
    private let doNotDisturb = DoNotDisturb(send: FocusShortcut.run)
    private let focusShortcut = FocusShortcut()
    private lazy var overlay = OverlayController(session: session)
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private let history = FocusHistory(localFile: AppDelegate.historyFile, cloudFolder: AppDelegate.cloudFolder)
    private let preferences = Preferences(cloudFolder: AppDelegate.cloudFolder)
    private var windows: [NSWindow] = []
    private lazy var statisticsWindow = makeWindow("Focus statistics", StatisticsView(history: history))
    private lazy var settingsWindow = makeWindow("Settings", SettingsView(preferences: preferences))
    private var previousApp: NSRunningApplication?
    private var wasFocusing = false
    private var ticker: Timer?
    private var activity: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "timer", accessibilityDescription: "FocusStint")
            button.imagePosition = .imageLeading
            button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            button.target = self
            button.action = #selector(togglePopover)
        }

        let content = NSHostingController(rootView: TimerPopover(
            session: session, doNotDisturb: doNotDisturb, focusShortcut: focusShortcut,
            history: history, preferences: preferences,
            showStatistics: { [weak self] in self?.showStatistics() },
            showSettings: { [weak self] in self?.showSettings() }))
        content.sizingOptions = .preferredContentSize
        popover.contentViewController = content
        popover.behavior = .transient
        popover.delegate = self
        applyAppearance()
        preferences.onAppearanceChange = { [weak self] in self?.applyAppearance() }

        session.onUpdate = { [weak self] in self?.sync() }
        session.onFocused = { [weak self] seconds, date in self?.history.add(seconds, on: date) }
        session.onBreakFinished = { NSSound(named: "Glass")?.play() }

        showPopoverOncePlaced()
        Task { await history.sync() }
        Task { await preferences.sync() }
    }

    /// At launch macOS needs a moment to place the menu bar icon, and a popover can't
    /// open from an icon that has no size yet.
    private func showPopoverOncePlaced(attemptsLeft: Int = 40) {
        if let window = statusItem.button?.window, window.frame.height > 0 {
            showPopover()
        } else if attemptsLeft > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                self.showPopoverOncePlaced(attemptsLeft: attemptsLeft - 1)
            }
        }
    }

    /// Waits for Do Not Disturb to be turned off before quitting.
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        // Otherwise the next tick would turn it on again while we wait.
        session.cancel()
        history.save()
        guard doNotDisturb.needsCleanup else { return .terminateNow }
        Task {
            await doNotDisturb.finish()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    /// Opening the app again while it runs shows the timer.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if !session.isOnBreak { showPopover() }
        return false
    }

    @objc private func togglePopover() {
        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button, !popover.isShown else { return }
        previousApp = NSWorkspace.shared.frontmostApplication
        NSApp.activate()
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        PanelBackground.add(to: popover)
        popover.contentViewController?.view.window?.makeKey()
        if doNotDisturb.isEnabled { Task { await focusShortcut.refresh() } }
        Task { await preferences.sync() }
    }

    private func showStatistics() {
        show(statisticsWindow)
        Task { await history.sync() }
    }

    private func showSettings() {
        show(settingsWindow)
        Task { await preferences.sync() }
    }

    private func show(_ window: NSWindow) {
        // The new window gets the keyboard, not the app that was in use before.
        previousApp = nil
        popover.performClose(nil)
        // Closing the panel makes the app in use before active again, and a plain
        // activate() leaves the window behind it.
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func makeWindow(_ title: String, _ content: some View) -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: content))
        window.title = title
        window.appearance = chosenAppearance
        windows.append(window)
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }

    /// Nil follows the system.
    private var chosenAppearance: NSAppearance? {
        switch preferences.appearance {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    /// Set on each window rather than on the whole app, which would also change the menu
    /// bar icon and make it hard to see on some wallpapers.
    private func applyAppearance() {
        popover.appearance = chosenAppearance
        windows.forEach { $0.appearance = chosenAppearance }
    }

    /// Gives the keyboard back to the app that was in use, unless another one was clicked.
    func popoverDidClose(_ notification: Notification) {
        if NSApp.isActive, let previousApp, previousApp != .current {
            NSApp.yieldActivation(to: previousApp)
            previousApp.activate()
        }
        previousApp = nil
    }

    /// Brings the menu bar, the ticker and the break screen in line with the session.
    private func sync() {
        let isIdle = session.phase == .idle
        statusItem.button?.title = isIdle ? "" : " \(session.remainingText)"
        let justStarted = !isIdle && ticker == nil
        setTicking(!isIdle)
        let isFocusing = !isIdle && !session.isOnBreak
        doNotDisturb.update(isFocusing: isFocusing)
        if wasFocusing, !isFocusing { Task { await history.sync() } }
        wasFocusing = isFocusing

        if justStarted || session.isOnBreak { popover.performClose(nil) }
        if session.isOnBreak {
            overlay.show()
        } else {
            overlay.hide()
        }
    }

    private func setTicking(_ ticking: Bool) {
        guard ticking != (ticker != nil) else { return }
        if ticking {
            // Keeps macOS from slowing the timer down while the app is in the background.
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "FocusStint running")
            let timer = Timer(
                timeInterval: 0.25, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
            RunLoop.main.add(timer, forMode: .common)
            ticker = timer
        } else {
            ticker?.invalidate()
            ticker = nil
            activity.map(ProcessInfo.processInfo.endActivity)
            activity = nil
        }
    }

    @objc private func tick() {
        session.tick()
    }

    private static var historyFile: URL {
        dataFolder.appending(path: "history.json")
    }

    private static var cloudFolder: URL {
        guard secondsPerMinute == 60 else { return dataFolder.appending(path: "iCloud") }
        return .homeDirectory.appending(path: "Library/Mobile Documents/com~apple~CloudDocs/FocusStint")
    }

    /// Shortened test sessions must not end up in the real statistics.
    private static var dataFolder: URL {
        secondsPerMinute == 60
            ? .applicationSupportDirectory.appending(path: "FocusStint")
            : .temporaryDirectory.appending(path: "FocusStint")
    }

    /// Debug builds can shorten a "minute" to try the whole cycle quickly.
    private static var secondsPerMinute: TimeInterval {
        #if DEBUG
        if let value = ProcessInfo.processInfo.environment["FOCUSSTINT_SECONDS_PER_MINUTE"],
           let seconds = TimeInterval(value), seconds > 0 {
            return seconds
        }
        #endif
        return 60
    }
}
