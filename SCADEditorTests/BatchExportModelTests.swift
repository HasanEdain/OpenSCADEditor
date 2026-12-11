import Foundation
import Testing
@testable import SCADEditor

/// A window's Export Variants… (`BatchExportModel`): which set file it
/// reads, what it keeps between exports, and the files a batch would replace.
@Suite("Export Variants — the window's model")
struct BatchExportModelTests {

    private static let document = URL(filePath: "/p/box.scad")
    private static let opened = URL(filePath: "/q/other.json")

    /// A reader answering `json` for any file, recording what it was asked for.
    private final class Reader {
        var json: String? = #"{"parameterSets": {"a": {}, "b": {}}}"#
        var asked: [URL] = []

        func read(_ file: URL, _: URL?) -> ParameterSetReading {
            asked.append(file)
            guard let json, let read = try? ParameterSetFile(data: Data(json.utf8)) else { return .missing(file) }
            return .read(read)
        }
    }

    private func model(_ reader: Reader) -> BatchExportModel {
        BatchExportModel(reader: { reader.read($0, $1) })
    }

    @Test func aSavedModelReadsTheSetFileBesideIt() {
        let reader = Reader(), model = model(reader)
        model.prepare(for: Self.document)
        #expect(reader.asked == [URL(filePath: "/p/box.json")])
        #expect(model.choices?.setFile.setNames == ["a", "b"])
    }

    @Test func anUnsavedModelReadsNothingUntilAFileIsOpened() {
        let reader = Reader(), model = model(reader)
        model.prepare(for: nil)
        #expect(reader.asked.isEmpty && model.reading == nil && model.choices == nil)
        model.use(Self.opened)
        #expect(reader.asked == [Self.opened])
        #expect(model.choices != nil)
    }

    @Test func anOpenedFileIsKeptForItsModelUntilAnotherModel() {
        let reader = Reader(), model = model(reader)
        model.prepare(for: Self.document)
        model.use(Self.opened)
        model.prepare(for: Self.document)
        #expect(model.setFile == Self.opened)
        model.prepare(for: URL(filePath: "/p/lid.scad"))
        #expect(model.setFile == URL(filePath: "/p/lid.json"))
    }

    @Test func formatsAreKeptAndSetsWhileTheFileNamesTheSameSets() throws {
        let reader = Reader(), model = model(reader)
        model.prepare(for: Self.document)
        model.choices?.chosenSets = [1]
        model.choices?.formats = [.threeMF]
        model.read()
        #expect(model.choices?.chosenSets == [1])
        reader.json = #"{"parameterSets": {"a": {}, "c": {}}}"#
        model.read()
        #expect(model.choices?.chosenSets == [0, 1])
        #expect(model.choices?.formats == [.threeMF])
        reader.json = nil
        model.read()
        #expect(model.choices == nil && model.reading == .missing(URL(filePath: "/p/box.json")))
    }

    @Test func aRefusalIsSaidOnlyForChoicesThatCantRun() {
        let reader = Reader(), model = model(reader)
        #expect(model.refusal == nil)
        model.prepare(for: Self.document)
        #expect(model.refusal == nil)
        model.choices?.formats = []
        #expect(model.refusal == .noFormats)
    }

    @Test func theFilesAlreadyInTheFolderAreTheOnesReplaced() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "BatchExportModel-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try Data().write(to: folder.appending(path: "B.stl"))
        let model = model(Reader())
        model.prepare(for: Self.document)
        let files = try #require(try model.choices?.files())
        #expect(model.existing(files).isEmpty)
        model.folder = folder
        // The volume ignores case, as the batch does.
        #expect(model.existing(files).map(\.fileName) == ["b.stl"])
    }

    @Test func aFinishedBatchIsClearedForTheNextExport() async throws {
        let model = model(Reader())
        model.prepare(for: Self.document)
        let files = try #require(try model.choices?.files())
        let setFile = try #require(model.choices?.setFile)
        let batch = BatchExportRun.Batch(text: "", document: nil, setFile: setFile, folder: FileManager.default.temporaryDirectory,
                                         executable: URL(filePath: "/stand-in"), searchPath: nil, features: [])
        model.run.start(files, of: batch, run: { _ in ProcessResult(exitCode: 1, output: "", duration: .zero) })
        await model.run.finished()
        #expect(model.run.hasStarted)
        model.prepare(for: Self.document)
        #expect(!model.run.hasStarted)
    }

    @Test(arguments: [
        (8, 3, 1, 0, true, "Rendering: 3 of 8 written, 1 failed"),
        (8, 8, 0, 0, false, "8 of 8 written"),
        (8, 3, 1, 4, false, "3 of 8 written, 1 failed, 4 stopped"),
    ])
    func theSummarySaysWhatWasWritten(_ total: Int, _ written: Int, _ failed: Int, _ stopped: Int, _ running: Bool, _ text: String) {
        #expect(BatchExportSummary(total: total, written: written, failed: failed, stopped: stopped, isRunning: running).text == text)
    }
}
