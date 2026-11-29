import AppKit
import SwiftUI

/// The window the completion list floats in, below the name being typed:
/// a borderless panel that never becomes key, so typing stays in the text
/// view, a child of the editor's window so it moves and closes with it.
final class CompletionPanel: NSPanel {

    private let host = NSHostingView(rootView: CompletionListView(session: nil))

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        isFloatingPanel = true
        hidesOnDeactivate = true
        hasShadow = true
        backgroundColor = .clear
        contentView = host
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Shows `session` with its top left at `origin` (screen coordinates),
    /// over `parent`; a click on a row calls `accept`.
    func show(_ session: CompletionSession, at origin: NSPoint, over parent: NSWindow,
              accept: @escaping (CompletionItem) -> Void) {
        host.rootView = CompletionListView(session: session, accept: accept)
        let size = NSSize(width: CompletionListView.width, height: CompletionListView.height(for: session.items.count))
        setFrame(NSRect(x: origin.x, y: origin.y - size.height, width: size.width, height: size.height), display: true)
        if parent != self.parent { parent.addChildWindow(self, ordered: .above) }
        orderFront(nil)
    }

    func hide() {
        parent?.removeChildWindow(self)
        orderOut(nil)
    }
}
