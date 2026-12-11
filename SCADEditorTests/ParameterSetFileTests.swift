import Foundation
import Testing
@testable import SCADEditor

/// A parameter-set file read as OpenSCAD's `-p` reads it (`ParameterSetFile`),
/// and the reading of one from disk (`ParameterSetReading`).
@Suite("Parameter-set files — read")
struct ParameterSetFileTests {

    /// A file in the format OpenSCAD's customizer saves (`Spikes/BatchCLI.md`).
    static let saved = """
        {
            "fileFormatVersion": "1",
            "parameterSets": {
                "small": { "teeth": "8", "finish": "gloss", "size": "1" },
                "1/8in": { "size": "3" },
                "Grande café": { "teeth": "16" },
                "numbers": { "teeth": 16, "size": 3 },
                "Small": { "size": "3" }
            }
        }
        """

    private func names(_ text: String) throws(ParameterSetFileError) -> [String] {
        try ParameterSetFile(data: Data(text.utf8)).setNames
    }

    private func refusal(_ data: Data) -> ParameterSetFileError? {
        do {
            _ = try ParameterSetFile(data: data)
            return nil
        } catch {
            return error
        }
    }

    @Test func aSavedFilesSetsComeInItsOrder() throws {
        #expect(try names(Self.saved) == ["small", "1/8in", "Grande café", "numbers", "Small"])
        let file = try ParameterSetFile(data: Data(Self.saved.utf8))
        #expect(file.data == Data(Self.saved.utf8))
    }

    @Test func aRepeatedNameIsKeptWhereverItIs() throws {
        #expect(try names(#"{"parameterSets": {"a": {}, "b": {}, "a": {"x": 1}}}"#) == ["a", "b", "a"])
    }

    @Test func noSetsIsAFileOfNone() throws {
        #expect(try names(#"{"parameterSets": {}}"#).isEmpty)
    }

    @Test(arguments: ["\u{FEFF}{\"parameterSets\": {\"a\": {}}}", #"{"parameterSets": {"a": {"size": 1e999}}}"#,
                      #"{"parameterSets": {"a": {"v": [1, {"deep": null}]}}, "other": true}"#])
    func whatOpenSCADReadsIsRead(_ text: String) throws {
        #expect(try names(text) == ["a"])
    }

    @Test(arguments: [#"{"parameterSets": {"a": {"size": NaN}}}"#, #"{"parameterSets": {"a": {}}} x"#,
                      #"{"parameterSets": {"a": {}}} {}"#, #"{"parameterSets": {"a": {},}}"#,
                      "{\"parameterSets\": {\"a\tb\": {}}}", #"{"parameterSets": {"a\ud800": {}}}"#,
                      #"{"parameterSets": {"a": {}}} // note"#, ""])
    func jsonOpenSCADCantReadIsRefused(_ text: String) {
        guard case .notJSON = refusal(Data(text.utf8)) else {
            Issue.record("not refused as JSON: \(text)")
            return
        }
    }

    @Test func invalidUTF8IsRefused() {
        let data = Data(#"{"parameterSets": {"a"#.utf8) + Data([0xFF]) + Data(#"": {}}}"#.utf8)
        guard case .notJSON = refusal(data) else {
            Issue.record("invalid UTF-8 read")
            return
        }
    }

    @Test(arguments: ["[]", "{}", #"{"sets": {}}"#, #"{"parameterSets": []}"#, #"{"parameterSets": {"a": 1}}"#,
                      #"{"parameterSets": {"a": {}, "b": "x"}}"#])
    func jsonThatIsntASetFileIsRefused(_ text: String) {
        #expect(refusal(Data(text.utf8)) == .notSetFile)
    }

    @Test func parameterSetsTwiceIsRefused() {
        #expect(refusal(Data(#"{"parameterSets": {"a": {}}, "parameterSets": {"b": {}}}"#.utf8)) == .repeatedParameterSets)
    }

    @Test func theSetFileBesideAModelTakesItsName() {
        #expect(ParameterSetFile.besideModel(URL(filePath: "/p/box.scad")) == URL(filePath: "/p/box.json"))
        #expect(ParameterSetFile.besideModel(URL(filePath: "/p/box.v2.scad")) == URL(filePath: "/p/box.v2.json"))
    }

    // MARK: Reading from disk

    private static let document = URL(filePath: "/Users/u/Projects/Gears/box.scad")
    private struct Unreadable: Error {}

    private func read(_ file: URL, _ status: FileStatus, contents: Data? = nil) -> ParameterSetReading {
        ParameterSetReading.read(file, for: Self.document, status: { _ in status }, contents: { _ in
            guard let contents else { throw Unreadable() }
            return contents
        })
    }

    @Test func aReadableFileIsRead() throws {
        let file = ParameterSetFile.besideModel(Self.document)
        #expect(read(file, .readable, contents: Data(Self.saved.utf8)) == .read(try ParameterSetFile(data: Data(Self.saved.utf8))))
    }

    @Test func aMissingFileIsMissing() {
        let file = ParameterSetFile.besideModel(Self.document)
        #expect(read(file, .missing) == .missing(file))
    }

    @Test func aFileNeedingAccessAsksForTheFolderItSharesWithTheModel() {
        let beside = ParameterSetFile.besideModel(Self.document)
        #expect(read(beside, .needsAccess) == .needsAccess(UnreadFile(file: beside, folder: Self.document.deletingLastPathComponent())))
        let elsewhere = URL(filePath: "/Users/u/Projects/Sets/gears.json")
        #expect(read(elsewhere, .needsAccess) == .needsAccess(UnreadFile(file: elsewhere, folder: URL(filePath: "/Users/u/Projects/", directoryHint: .isDirectory))))
        // An unsaved model asks for the file's own folder.
        let unsaved = ParameterSetReading.read(elsewhere, for: nil, status: { _ in .needsAccess })
        #expect(unsaved == .needsAccess(UnreadFile(file: elsewhere, folder: elsewhere.deletingLastPathComponent())))
    }

    @Test func aFileThatWontReadOrIsntASetFileSaysSo() {
        let file = ParameterSetFile.besideModel(Self.document)
        guard case .failed(let failed, _) = read(file, .readable) else {
            Issue.record("a read failure wasn't reported")
            return
        }
        #expect(failed == file)
        #expect(read(file, .readable, contents: Data("[]".utf8)) == .refused(file: file, .notSetFile))
    }

    @Test func messagesSayWhatsWrong() {
        #expect(ParameterSetFileError.notSetFile.message
                == "the set file isn't a parameter-set file: JSON with a \"parameterSets\" object of sets")
        #expect(ParameterSetFileError.notJSON("x").message == "the set file isn't JSON as OpenSCAD reads it: x")
    }
}
