import Foundation
import Testing
@testable import SCADEditor

/// Export Variants…'s choices made into the files a batch writes, through
/// the batch naming rule (`BatchExportChoices`).
@Suite("Export Variants — choices")
struct BatchExportChoicesTests {

    private func choices(_ names: [String]) throws -> BatchExportChoices {
        let members = names.map { "\"\($0)\": {}" }.joined(separator: ", ")
        return BatchExportChoices(setFile: try ParameterSetFile(data: Data("{\"parameterSets\": {\(members)}}".utf8)))
    }

    private func refusal(_ choices: BatchExportChoices) -> BatchNamingRefusal? {
        do {
            _ = try choices.files()
            return nil
        } catch {
            return error
        }
    }

    @Test func everySetStartsChosenInBinarySTL() throws {
        let files = try choices(["small", "large"]).files()
        #expect(files.map(\.fileName) == ["small.stl", "large.stl"])
        #expect(files.allSatisfy { $0.format == .stl })
    }

    @Test func theChosenSetsComeInTheFilesOrderEachInTheSheetsFormatOrder() throws {
        var chosen = try choices(["a", "b", "c"])
        chosen.chosenSets = [2, 0]
        chosen.formats = [.wrl, .threeMF, .stl]
        #expect(try chosen.files().map(\.fileName) == ["a.stl", "a.3mf", "a.wrl", "c.stl", "c.3mf", "c.wrl"])
    }

    @Test func aRepeatedNameIsRefusedThoughOnlyOneOfItsRowsIsChosen() throws {
        var chosen = try choices(["a", "b", "a"])
        chosen.chosenSets = [2]
        #expect(refusal(chosen) == .repeatedSet("a"))
        // A repeat that isn't chosen doesn't stop the rest.
        chosen.chosenSets = [1]
        #expect(try chosen.files().map(\.fileName) == ["b.stl"])
    }

    @Test func nothingChosenOrNothingToChooseIsRefused() throws {
        var none = try choices(["a"])
        none.chosenSets = []
        #expect(refusal(none) == .noSetChosen)
        var noFormat = try choices(["a"])
        noFormat.formats = []
        #expect(refusal(noFormat) == .noFormats)
        #expect(refusal(try choices([])) == .noSets)
    }

    @Test func theNamingRuleStillHolds() throws {
        #expect(refusal(try choices(["small", "Small"])) == .collision(first: "small", second: "Small", file: "Small.stl"))
        var apart = try choices(["small", "Small"])
        apart.chosenSets = [1]
        #expect(try apart.files().map(\.fileName) == ["Small.stl"])
    }
}
