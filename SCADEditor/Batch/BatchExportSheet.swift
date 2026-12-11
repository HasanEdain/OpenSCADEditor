import SwiftUI

/// Export Variants…: the sets of the model's set file and the formats to
/// write them in, each a checkbox, and the folder to write into; then each
/// file's progress. A batch the naming rule refuses says why, and Export
/// stays off, before anything renders.
struct BatchExportSheet: View {

    @Bindable var model: BatchExportModel
    let export: () -> Void
    let openSetFile: () -> Void
    let chooseFolder: () -> Void
    let grantAccess: (UnreadFile) -> Void
    let chooseOpenSCAD: () -> Void
    let done: () -> Void

    private static let width: CGFloat = 520
    private static let spacing: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            Text("Export Variants").font(.title2)
            if model.run.hasStarted {
                BatchProgressList(files: model.run.files, states: model.run.states)
                BatchExportSummary(run: model.run)
            } else if let choices = SwiftUI.Binding($model.choices) {
                choosing(choices)
            } else {
                BatchSetFileStatus(reading: model.reading, open: openSetFile, grantAccess: grantAccess)
            }
            buttons
        }
        .padding()
        .frame(width: Self.width)
        .interactiveDismissDisabled(model.run.isRunning)
    }

    private func choosing(_ choices: SwiftUI.Binding<BatchExportChoices>) -> some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            HStack {
                Text(model.setFile?.lastPathComponent ?? "").foregroundStyle(.secondary)
                Spacer()
                Button("Open Another…", action: openSetFile)
            }
            BatchSetList(names: choices.wrappedValue.setFile.setNames, chosen: choices.chosenSets)
            BatchFormatChoices(formats: choices.formats)
            BatchFolderRow(folder: model.folder, choose: chooseFolder)
            if let refusal = model.refusal {
                Label(Self.sentence(refusal.message), systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.red)
                    .textSelection(.enabled)
            }
            if let problem = model.openSCADProblem {
                HStack {
                    Text(problem).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    Button("Choose OpenSCAD…", action: chooseOpenSCAD)
                }
            }
        }
    }

    /// A refusal's message, written in the script's lower case, as a sentence.
    private static func sentence(_ message: String) -> String {
        message.prefix(1).uppercased() + message.dropFirst() + "."
    }

    @ViewBuilder private var buttons: some View {
        HStack {
            Spacer()
            if model.run.isRunning {
                Button("Stop") { model.run.stop() }
            } else if model.run.hasStarted {
                Button("Done", action: done).keyboardShortcut(.defaultAction)
            } else {
                Button("Cancel", action: done).keyboardShortcut(.cancelAction)
                Button("Export", action: export)
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.choices == nil || model.refusal != nil || model.folder == nil)
            }
        }
    }
}

/// A model whose reader finds `json` beside the model, for previews.
private func previewModel(_ json: String?) -> BatchExportModel {
    let model = BatchExportModel(reader: { file, _ in
        guard let json, let read = try? ParameterSetFile(data: Data(json.utf8)) else { return .missing(file) }
        return .read(read)
    })
    model.prepare(for: URL(filePath: "/p/box.scad"))
    return model
}

#Preview("Choosing") {
    let model = previewModel(#"{"parameterSets": {"small": {}, "1/8in": {}, "Grande café": {}}}"#)
    model.folder = URL(filePath: "/p/Prints/")
    return BatchExportSheet(model: model, export: {}, openSetFile: {}, chooseFolder: {}, grantAccess: { _ in },
                            chooseOpenSCAD: {}, done: {})
}

#Preview("Refused") {
    BatchExportSheet(model: previewModel(#"{"parameterSets": {"small": {}, "Small": {}}}"#), export: {}, openSetFile: {},
                     chooseFolder: {}, grantAccess: { _ in }, chooseOpenSCAD: {}, done: {})
}

#Preview("No set file") {
    BatchExportSheet(model: previewModel(nil), export: {}, openSetFile: {}, chooseFolder: {}, grantAccess: { _ in },
                     chooseOpenSCAD: {}, done: {})
}
