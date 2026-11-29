import SwiftUI

/// The extract popover: the new module's or function's name, started with
/// a suggestion, and what extracting would make, or why it can't. Return
/// extracts; Esc cancels.
struct ExtractView: View {

    @Bindable var model: ExtractModel
    @FocusState private var focused: Bool

    var body: some View {
        Form {
            TextField(model.kind == .expression ? "Function" : "Module", text: $model.name)
                .focused($focused)
                .onSubmit { model.extract() }
                .disabled(model.kind == nil)
            // As Markdown, so a quoted name shows as code.
            Text(LocalizedStringKey(model.status))
                .font(.callout)
                .foregroundStyle(model.isRefused ? Color(nsColor: .systemRed) : Color(nsColor: .secondaryLabelColor))
                .textSelection(.enabled)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { model.cancel() }
                    .keyboardShortcut(.cancelAction)
                Button(Self.extractTitle) { model.extract() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.isRefused)
            }
        }
        .formStyle(.columns)
        .padding(Self.padding)
        .frame(width: Self.width)
        // Once the popover has shown: it gives its first field the keyboard as it shows.
        .onChange(of: model.hasShown) { _, shown in
            if shown { focused = true }
        }
    }

    static let extractTitle = "Extract"

    private static let padding: CGFloat = 14
    private static let width: CGFloat = 360
}

private func previewModel(_ text: String, selecting selected: String, name: String) -> ExtractModel {
    let source = SourceText(text)
    let tree = Parser.parse(source)
    let resolution = ScopeResolution(tree)
    let start = text.range(of: selected).map { text.utf8.distance(from: text.startIndex, to: $0.lowerBound) } ?? 0
    let range = SourceRange(start: SourceOffset(utf8: start), end: SourceOffset(utf8: start + selected.utf8.count))
        ?? SourceRange(emptyAt: SourceOffset(utf8: 0))
    return ExtractModel(kind: ExtractSelection.find(range, in: tree)?.kind, name: name) { name in
        ExtractPlan.make(selecting: range, named: name, in: resolution, source: source)
    }
}

private let previewText = "module knob(r) {\n  depth = 5;\n  translate([0, 0, depth]) cylinder(r = r, h = 2);\n}\nknob(3);\n"

#Preview("A module") {
    ExtractView(model: previewModel(previewText, selecting: "translate([0, 0, depth]) cylinder(r = r, h = 2);", name: "part"))
}

#Preview("A function") {
    ExtractView(model: previewModel(previewText, selecting: "[0, 0, depth]", name: "value"))
}

#Preview("Not whole") {
    ExtractView(model: previewModel(previewText, selecting: "cylinder(r", name: "part"))
}

#Preview("Name taken") {
    ExtractView(model: previewModel(previewText, selecting: "translate([0, 0, depth]) cylinder(r = r, h = 2);", name: "knob"))
}
