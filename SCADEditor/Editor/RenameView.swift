import SwiftUI

/// The rename popover: the definition to rename (typed, completing from
/// the file's own definitions, or the one at the caret), the new name, and
/// what renaming would do, or why it can't. Return renames; Esc cancels.
struct RenameView: View {

    @Bindable var model: RenameModel
    @FocusState private var focus: Field?

    /// The field typed in first: the new name when the caret chose the definition.
    enum Field: Hashable {
        case name, newName
    }

    var body: some View {
        Form {
            if !model.isFixed {
                TextField("Rename", text: $model.typedName)
                    .focused($focus, equals: .name)
                    .textInputSuggestions(model.suggestions) { candidate in
                        Label(candidate.name, systemImage: Self.icon(for: candidate.kind))
                            .badge(Text(candidate.detail))
                            .textInputCompletion(candidate.name)
                    }
            }
            if !model.isFixed, !model.sameNamed.isEmpty {
                Picker("Which", selection: $model.chosen) {
                    ForEach(model.sameNamed) { Text("\($0.name) · \($0.detail)").tag(Optional($0)) }
                }
            }
            TextField("to", text: $model.newName)
                .focused($focus, equals: .newName)
                .onSubmit { model.rename() }
            // As Markdown, so a quoted name shows as code.
            Text(LocalizedStringKey(status))
                .font(.callout)
                .foregroundStyle(isRefused ? Color(nsColor: .systemRed) : Color(nsColor: .secondaryLabelColor))
                .textSelection(.enabled)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { model.cancel() }
                    .keyboardShortcut(.cancelAction)
                Button(model.changesMeaning ? Self.changeTitle : Self.renameTitle) { model.rename() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(!canRename)
            }
        }
        .formStyle(.columns)
        .padding(Self.padding)
        .frame(width: Self.width)
        // Once the popover has shown (`RenameModel.hasShown`): a focus set on
        // appearing was replaced, and the first field's completions covered the next.
        .onChange(of: model.hasShown) { _, shown in
            if shown { focus = model.chosen == nil ? .name : .newName }
        }
    }

    private var status: String {
        switch model.outcome {
        case .success(let plan) where plan.change != nil: plan.change?.message ?? ""
        case .success(let plan): plan.ranges.count == 1 ? "1 place changes" : "\(plan.ranges.count) places change"
        case .failure(let refusal): refusal.message
        case nil: model.chosen == nil ? "Type the name to rename" : "Type the new name"
        }
    }

    private var isRefused: Bool {
        if case .failure = model.outcome { true } else { false }
    }

    private var canRename: Bool {
        if case .success = model.outcome { true } else { false }
    }

    static func icon(for kind: Binding.Kind) -> String {
        switch kind {
        case .module: "m.square"
        case .function: "f.square"
        default: "v.square"
        }
    }

    static let renameTitle = "Rename"
    static let changeTitle = "Rename and Change Meaning"

    private static let padding: CGFloat = 14
    private static let width: CGFloat = 360
}

private let previewText = "module box(w) { cube(w); }\nbox(w = 2);\nmodule lid(w) { cube(w); }\nx = 1;\necho(x);\n"

private func previewModel(choosing name: String?, newName: String) -> RenameModel {
    let source = SourceText(previewText)
    let resolution = ScopeResolution(Parser.parse(source))
    let candidates = RenameCandidate.all(in: resolution)
    let model = RenameModel(candidates: candidates, chosen: candidates.first { $0.name == name }) { candidate, newName in
        RenamePlan.make(renaming: candidate.location, to: newName, in: resolution, source: source)
    }
    model.newName = newName
    return model
}

#Preview("Ready to rename") {
    RenameView(model: previewModel(choosing: "box", newName: "crate"))
}

#Preview("Refused") {
    RenameView(model: previewModel(choosing: "box", newName: "cube"))
}

#Preview("Nothing chosen yet") {
    RenameView(model: previewModel(choosing: nil, newName: ""))
}

#Preview("Two of the name") {
    let model = previewModel(choosing: nil, newName: "")
    model.typedName = "w"
    return RenameView(model: model)
}

#Preview("Rename apart") {
    let source = SourceText("x = 1;\necho(x);\nx = x + 1;\necho(x);\n")
    let resolution = ScopeResolution(Parser.parse(source))
    // A reassigned variable's candidate is its last assignment: the overwrite.
    let candidate = RenameCandidate.all(in: resolution).first { $0.name == "x" }
    let model = RenameModel(candidates: candidate.map { [$0] } ?? [], chosen: candidate,
                            newName: RenamePlan.freeName(splitting: "x", in: resolution), isFixed: true) { candidate, newName in
        RenamePlan.splitting(at: candidate.location, to: newName, in: resolution, source: source)
    }
    return RenameView(model: model)
}
