import SwiftUI

/// The Surround With… popover: a name field filtering the modules that take
/// children, the list (↑ and ↓ choose, a click or Return accepts), and what
/// it wraps or why it can't. Esc cancels.
struct SurroundView: View {

    @Bindable var model: SurroundModel
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            TextField("Module", text: $model.filter)
                .focused($focused)
                .onSubmit { model.accept() }
                .onKeyPress(.upArrow) { model.move(by: -1); return .handled }
                .onKeyPress(.downArrow) { model.move(by: 1); return .handled }
                .disabled(model.refusal != nil)
            if model.refusal == nil {
                CompletionListView(session: model.session) { model.accept($0) }
                    .frame(height: CompletionListView.height(for: CompletionListView.visibleRows))
            }
            // As Markdown, so a quoted name shows as code.
            Text(LocalizedStringKey(model.status))
                .font(.callout)
                .foregroundStyle(model.refusal != nil ? Color(nsColor: .systemRed) : Color(nsColor: .secondaryLabelColor))
                .textSelection(.enabled)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { model.cancel() }
                    .keyboardShortcut(.cancelAction)
                Button(Self.surroundTitle) { model.accept() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.canSurround)
            }
        }
        .padding(Self.padding)
        .frame(width: CompletionListView.width + 2 * Self.padding)
        // Once the popover has shown: it gives its first field the keyboard as it shows.
        .onChange(of: model.hasShown) { _, shown in
            if shown { focused = true }
        }
    }

    static let surroundTitle = "Surround"

    private static let padding: CGFloat = 14
    private static let spacing: CGFloat = 8
}

private func previewModel(_ marked: String, filter: String = "") -> SurroundModel {
    let parts = marked.components(separatedBy: "|")
    let text = parts.joined(), caret = SourceOffset(utf8: parts.first?.utf8.count ?? 0)
    let source = SourceText(text)
    let resolution = ScopeResolution(Parser.parse(source))
    let model = SurroundModel(SurroundTarget.find(SourceRange(emptyAt: caret), in: resolution), source: source) { word in
        SurroundCandidates.items(matching: word, at: caret, in: resolution)
    }
    model.filter = filter
    return model
}

private let previewText = "module around(n) { for (i = [0 : n - 1]) rotate([0, 0, i * 30]) children(); }\n"

#Preview("Offered") {
    SurroundView(model: previewModel(previewText + "|cube(10);"))
}

#Preview("Filtered") {
    SurroundView(model: previewModel(previewText + "|cube(10);", filter: "tr"))
}

#Preview("Nothing matches") {
    SurroundView(model: previewModel(previewText + "|cube(10);", filter: "zz"))
}

#Preview("Refused") {
    SurroundView(model: previewModel("difference() { |if (a) cube(5); sphere(1); }"))
}

#Preview("A long statement") {
    SurroundView(model: previewModel("|translate([10, 20, 30]) rotate([0, 0, 45]) scale([1, 2, 3])\n    cube(10);"))
}
