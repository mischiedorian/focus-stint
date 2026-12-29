import AppKit
import FocusStintCore
import SwiftUI

/// Darkens every screen during a break and shows the break timer on one of them.
@MainActor
final class OverlayController: NSObject {
    private let session: PomodoroSession
    private var panels: [OverlayPanel] = []

    init(session: PomodoroSession) {
        self.session = session
        super.init()
        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func show() {
        guard panels.isEmpty else { return }
        makePanels()
        panels.forEach { $0.alphaValue = 0 }
        orderFront()
        fade(panels, to: 1, duration: 1.2)
    }

    func hide() {
        guard !panels.isEmpty else { return }
        let closing = panels
        panels = []
        // Let clicks through right away instead of after the fade.
        closing.forEach { $0.ignoresMouseEvents = true }
        fade(closing, to: 0, duration: 0.4) {
            closing.forEach { $0.orderOut(nil) }
        }
    }

    /// A display was plugged in, removed or rearranged: cover the new layout.
    @objc private func screensChanged() {
        guard !panels.isEmpty else { return }
        let old = panels
        makePanels()
        orderFront()
        old.forEach { $0.orderOut(nil) }
    }

    private func makePanels() {
        let pointer = NSEvent.mouseLocation
        let timerScreen = NSScreen.screens.first { NSMouseInRect(pointer, $0.frame, false) } ?? NSScreen.main
        panels = NSScreen.screens.map { screen in
            let showsTimer = screen == timerScreen
            let panel = OverlayPanel(screen: screen, takesKeyboard: showsTimer)
            if showsTimer {
                panel.contentView = FirstClickHostingView(rootView: BreakView(session: session))
            }
            return panel
        }
    }

    private func orderFront() {
        for panel in panels {
            panel.orderFrontRegardless()
            if panel.canBecomeKey { panel.makeKey() }
        }
    }

    private func fade(
        _ panels: [OverlayPanel], to alpha: CGFloat, duration: TimeInterval,
        then completion: (@MainActor @Sendable () -> Void)? = nil
    ) {
        NSAnimationContext.runAnimationGroup { context in
            context.duration = duration
            panels.forEach { $0.animator().alphaValue = alpha }
        } completionHandler: {
            MainActor.assumeIsolated { completion?() }
        }
    }
}

final class OverlayPanel: NSPanel {
    private let takesKeyboard: Bool

    init(screen: NSScreen, takesKeyboard: Bool) {
        self.takesKeyboard = takesKeyboard
        super.init(
            contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        // Above the menu bar, the Dock and full-screen apps, on every space.
        level = .screenSaver
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = NSColor.black.withAlphaComponent(0.86)
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        ignoresMouseEvents = false
        animationBehavior = .none
        setFrame(screen.frame, display: false)
    }

    override var canBecomeKey: Bool { takesKeyboard }

    /// Swallows whatever was being typed when the break started, without the alert sound.
    override func keyDown(with event: NSEvent) {}
}

/// Makes buttons react to the first click even when the panel is not the key window.
final class FirstClickHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
