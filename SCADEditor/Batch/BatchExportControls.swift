import SwiftUI
import os

/// A document window's Export Variants… (Model menu, through
/// `exportVariantsAction`): the sheet (`BatchExportSheet`) for the window's
/// model, rendering the editor's current text as Render does, with the
/// OpenSCAD chosen, its library search path and the experimental features
/// its preferences turn on. Files already in the folder are replaced only
/// once the user says so.
struct BatchExportControls: ViewModifier {

    let document: SCADDocument
    let fileURL: URL?
    @State private var model = BatchExportModel()
    @State private var isPresented = false
    /// Files of the batch about to run that are in the folder already, awaiting Replace.
    @State private var replacing: [BatchFile] = []
    @Environment(OpenSCADLocator.self) private var locator
    @Environment(OpenSCADFeatureAccess.self) private var features
    @Environment(LibraryAccess.self) private var libraries

    func body(content: Content) -> some View {
        content
            .focusedSceneValue(\.exportVariantsAction, ExportVariantsAction(present: present))
            .sheet(isPresented: $isPresented) {
                sheet
            }
            .onChange(of: libraries.grantsVersion) {
                // A folder granted may hold the set file it couldn't read.
                if isPresented { model.read() }
            }
            .onChange(of: locator.status) {
                if locator.status.isReady { model.openSCADProblem = nil }
            }
    }

    /// The sheet, and the alert asking before files are replaced.
    private var sheet: some View {
        BatchExportSheet(model: model, export: export,
                         openSetFile: {
                             BatchExportPanels.openSetFile(startingAt: fileURL?.deletingLastPathComponent()) { model.use($0) }
                         },
                         chooseFolder: {
                             BatchExportPanels.chooseFolder(startingAt: model.folder ?? fileURL?.deletingLastPathComponent()) {
                                 model.folder = $0
                             }
                         },
                         grantAccess: { FolderGrantPanel.ask(for: $0, through: libraries) },
                         chooseOpenSCAD: { Task { await locator.choose() } },
                         done: { isPresented = false })
            .alert(replaceTitle, isPresented: SwiftUI.Binding(get: { !replacing.isEmpty }, set: { if !$0 { replacing = [] } })) {
                Button("Replace", role: .destructive) { start() }
                Button("Cancel", role: .cancel) { replacing = [] }
            } message: {
                Text(replacing.prefix(Self.namesShown).map(\.fileName).joined(separator: ", ")
                     + (replacing.count > Self.namesShown ? ", …" : ""))
            }
    }

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "batch")

    /// How many of the files to be replaced the alert names.
    private static let namesShown = 5

    private var replaceTitle: String {
        let folder = model.folder?.lastPathComponent ?? ""
        return replacing.count == 1 ? "Replace a file in “\(folder)”?" : "Replace \(replacing.count) files in “\(folder)”?"
    }

    private func present() {
        model.prepare(for: fileURL)
        isPresented = true
    }

    /// Checks OpenSCAD, then asks before replacing files, then starts.
    private func export() {
        Task {
            await locator.refresh()
            guard locator.status.isReady, locator.install != nil else {
                model.openSCADProblem = locator.status.message
                return
            }
            guard let files = try? model.choices?.files() else {
                Self.logger.error("Export ran without choices that make files")
                return
            }
            let existing = model.existing(files)
            if existing.isEmpty { start() } else { replacing = existing }
        }
    }

    private func start() {
        replacing = []
        guard let install = locator.install, let choices = model.choices, let folder = model.folder,
              let files = try? choices.files() else {
            Self.logger.error("a batch couldn't start: OpenSCAD, the choices or the folder went missing")
            return
        }
        let batch = BatchExportRun.Batch(text: document.text, document: fileURL, setFile: choices.setFile, folder: folder,
                                         executable: install.executableURL,
                                         searchPath: LibrarySearchPath(openscad: install.bundleURL),
                                         features: features.status.enabled)
        model.run.start(files, of: batch)
    }
}

extension FocusedValues {
    /// The front document window's Export Variants…, for the Model menu.
    @Entry var exportVariantsAction: ExportVariantsAction?
}
