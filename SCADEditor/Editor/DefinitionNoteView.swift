import SwiftUI

/// The note a jump to definition shows at a name it can't jump from: where
/// the name comes from.
struct DefinitionNoteView: View {

    let note: String

    var body: some View {
        Text(note)
            .font(.callout)
            .textSelection(.enabled)
            .padding(Self.padding)
            .fixedSize()
    }

    private static let padding: CGFloat = 10
}

#Preview("From a used file") {
    DefinitionNoteView(note: "gear: module in gears.scad, line 412")
}

#Preview("Built-in") {
    DefinitionNoteView(note: "cube: built-in module")
}

#Preview("Set by the caller") {
    DefinitionNoteView(note: "$fn: set by whoever calls this module")
}
