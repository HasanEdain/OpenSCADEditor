import AppKit
import SwiftUI

/// The Model menu: Render (F6, as in OpenSCAD) and Export Variants…, for
/// the front document window; gray when no document window is in front.
struct ModelCommands: Commands {

    @FocusedValue(\.renderAction) private var render
    @FocusedValue(\.exportVariantsAction) private var exportVariants

    /// F6, a function key, as a menu key: no modifiers.
    static let renderShortcut: KeyboardShortcut? = Unicode.Scalar(UInt16(NSF6FunctionKey))
        .map { KeyboardShortcut(KeyEquivalent(Character($0)), modifiers: []) }

    var body: some Commands {
        CommandMenu("Model") {
            Button(RenderControls.title) { render?() }
                .keyboardShortcut(Self.renderShortcut)
                .disabled(render == nil)
            Button(ExportVariantsAction.title) { exportVariants?() }
                .disabled(exportVariants == nil)
        }
    }
}
