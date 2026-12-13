import AppKit
import SwiftUI

/// An empty view that records the window it is placed in into `reference`.
struct WindowReader: NSViewRepresentable {

    let reference: WindowReference

    func makeNSView(context: Context) -> Probe {
        Probe(reference: reference)
    }

    func updateNSView(_ probe: Probe, context: Context) {
        probe.reference = reference
        reference.window = probe.window
    }

    final class Probe: NSView {

        var reference: WindowReference

        init(reference: WindowReference) {
            self.reference = reference
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            nil
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            reference.window = window
        }
    }
}

#Preview {
    WindowReader(reference: WindowReference())
        .frame(width: 10, height: 10)
}
