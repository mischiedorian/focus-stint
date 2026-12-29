import SwiftUI

extension Color {
    /// Dark enough for white text on top.
    static let tomatoButton = Color(red: 0.83, green: 0.27, blue: 0.18)
    /// The quiet fill behind buttons and fields.
    static let control = Color.primary.opacity(0.07)
}

/// A solid background for the whole panel, arrow included: white in light mode, near
/// black in dark mode. The standard one is see-through and looks grey.
final class PanelBackground: NSView {
    static func add(to popover: NSPopover) {
        guard let content = popover.contentViewController?.view, let frame = content.superview,
              !frame.subviews.contains(where: { $0 is PanelBackground }) else { return }
        let background = PanelBackground(frame: frame.bounds)
        background.autoresizingMask = [.width, .height]
        frame.addSubview(background, positioned: .below, relativeTo: content)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.textBackgroundColor.setFill()
        dirtyRect.fill()
    }
}

/// A quiet button. The selected one is tinted.
struct PanelButtonStyle: ButtonStyle {
    var isSelected = false

    func makeBody(configuration: Configuration) -> some View {
        HoverReader { isHovered in
            configuration.label
                .padding(.horizontal, 10)
                .frame(minHeight: 26)
                .background(isSelected ? Color.tomato.opacity(0.2) : .control, in: shape)
                .background(Color.primary.opacity(configuration.isPressed ? 0.1 : isHovered ? 0.05 : 0), in: shape)
                .contentShape(shape)
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 7) }
}

/// The one main action of the panel.
struct MainButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverReader { isHovered in
            configuration.label
                .fontWeight(.semibold)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 34)
                .background(Color.tomatoButton, in: shape)
                .brightness(configuration.isPressed ? -0.08 : isHovered ? 0.04 : 0)
                .contentShape(shape)
        }
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: 9) }
}

private struct HoverReader<Content: View>: View {
    @ViewBuilder let content: (Bool) -> Content
    @State private var isHovered = false

    var body: some View {
        content(isHovered).onHover { isHovered = $0 }
    }
}
