import Foundation

/// One window's Export Variants…: the set file read (the one OpenSCAD's
/// customizer keeps beside the model, or one opened), the sets and formats
/// chosen from it, the output folder, and the batch run. Kept by the window,
/// so a second export starts from the first's choices and folder.
@Observable
final class BatchExportModel {

    typealias Reader = (_ setFile: URL, _ document: URL?) -> ParameterSetReading

    /// The saved model, `nil` while unsaved.
    private(set) var document: URL?
    /// The set file read, `nil` until one is known: none beside an unsaved model.
    private(set) var setFile: URL?
    private(set) var reading: ParameterSetReading?
    /// What to export, once a set file is read.
    var choices: BatchExportChoices?
    /// Where the files go, chosen in a panel.
    var folder: URL?
    /// Why OpenSCAD can't render, when Export found it not ready.
    var openSCADProblem: String?
    private(set) var run = BatchExportRun()
    private let reader: Reader

    init(reader: @escaping Reader = { ParameterSetReading.read($0, for: $1) }) {
        self.reader = reader
    }

    /// Readies the sheet for the model at `document`: the set file beside
    /// it, unless one was opened for this model already. A finished batch's
    /// files are cleared; a running one is kept.
    func prepare(for document: URL?) {
        guard !run.isRunning else { return }
        if run.hasStarted { run = BatchExportRun() }
        openSCADProblem = nil
        if document != self.document || setFile == nil {
            self.document = document
            setFile = document.map(ParameterSetFile.besideModel)
        }
        read()
    }

    /// Reads `setFile`, opened by the user, in place of the one beside the model.
    func use(_ setFile: URL) {
        self.setFile = setFile
        read()
    }

    /// Reads the set file again, keeping the formats chosen, and the sets
    /// chosen while the file names the same sets.
    func read() {
        guard let setFile else {
            reading = nil
            choices = nil
            return
        }
        let reading = reader(setFile, document)
        self.reading = reading
        guard case .read(let file) = reading else {
            choices = nil
            return
        }
        var renewed = BatchExportChoices(setFile: file)
        if let kept = choices {
            renewed.formats = kept.formats
            if Self.bytes(of: kept.setFile.setNames) == Self.bytes(of: file.setNames) { renewed.chosenSets = kept.chosenSets }
        }
        choices = renewed
    }

    /// Names by their bytes, as the batch compares them.
    private static func bytes(of names: [String]) -> [[UInt8]] {
        names.map { Array($0.utf8) }
    }

    /// Why Export can't run with these choices, before anything renders.
    var refusal: BatchNamingRefusal? {
        guard let choices else { return nil }
        do {
            _ = try choices.files()
            return nil
        } catch {
            return error
        }
    }

    /// The files a batch would write that are in the folder already.
    func existing(_ files: [BatchFile]) -> [BatchFile] {
        guard let folder else { return [] }
        return files.filter { FileManager.default.fileExists(atPath: folder.appending(path: $0.fileName).path(percentEncoded: false)) }
    }
}
