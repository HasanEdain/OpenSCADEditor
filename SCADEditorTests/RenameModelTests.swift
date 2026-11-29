import Foundation
import Testing
@testable import SCADEditor

/// The rename popover's choices: the file's definitions it completes from,
/// the one at the caret, and what the fields say would happen.
@Suite("Rename — the popover's choices")
struct RenameModelTests {

    private static let text = "module FooBar(w) { cube(w); }\nFooBar(w = 2);\nmodule lid(w) {}\nx = 1;\nx = 2;\necho(x);\n$fn = 8;\n"
    private let source = SourceText(Self.text)
    private var resolution: ScopeResolution { ScopeResolution(Parser.parse(source)) }

    private func model(choosing name: String? = nil) -> RenameModel {
        let resolution = resolution, source = source
        let candidates = RenameCandidate.all(in: resolution)
        return RenameModel(candidates: candidates, chosen: candidates.first { $0.name == name }) {
            RenamePlan.make(renaming: $0.location, to: $1, in: resolution, source: source)
        }
    }

    private func offset(of marker: String, plus: Int = 0) -> SourceOffset {
        let at = (Self.text as NSString).range(of: marker).location
        return SourceOffset(utf8: (Self.text as NSString).substring(to: at).utf8.count + plus)
    }

    @Test func theCandidatesAreTheFilesDefinitionsOnceEach() {
        let candidates = RenameCandidate.all(in: resolution)
        #expect(candidates.map(\.name) == ["FooBar", "w", "lid", "w", "x"])
        #expect(candidates.map(\.detail) == ["module · line 1", "parameter · line 1", "module · line 3",
                                             "parameter · line 3", "variable · line 5"])
    }

    @Test func typingCompletesFromThemIgnoringCase() {
        let model = model()
        model.typedName = "fo"
        #expect(model.suggestions.map(\.name) == ["FooBar"])
        model.typedName = "FooBar"
        #expect(model.chosen?.name == "FooBar")
    }

    @Test func twoOfTheNameAskWhich() {
        let model = model()
        model.typedName = "w"
        #expect(model.chosen == nil)
        #expect(model.sameNamed.map(\.detail) == ["parameter · line 1", "parameter · line 3"])
    }

    @Test func theCaretChoosesTheDefinitionItIsOn() {
        let candidates = RenameCandidate.all(in: resolution)
        #expect(RenameCandidate.at(offset(of: "FooBar(w = 2)", plus: 1), in: resolution, among: candidates)?.line == 1)
        #expect(RenameCandidate.at(offset(of: "x = 1"), in: resolution, among: candidates)?.line == 5)   // the last assignment
        #expect(RenameCandidate.at(offset(of: "x);"), in: resolution, among: candidates)?.name == "x")
        #expect(RenameCandidate.at(offset(of: "cube"), in: resolution, among: candidates) == nil)        // a built-in
    }

    @Test func theOutcomeIsThePlanOrTheRefusal() {
        let model = model(choosing: "FooBar")
        #expect(model.outcome == nil)                                                // still its own name
        model.newName = "Bazz"
        if case .success(let plan) = model.outcome { #expect(plan.ranges.count == 2) } else { Issue.record("no plan") }
        model.newName = "lid"
        #expect(model.outcome == .failure(.alreadyDefined(name: "lid", line: 3)))
    }

    @Test func renamingCommitsOnlyAPlan() {
        let model = model(choosing: "FooBar")
        var committed: RenamePlan?
        model.commit = { committed = $0 }
        model.newName = "cube"
        model.rename()
        #expect(committed == nil)
        model.newName = "Bazz"
        model.rename()
        #expect(committed?.newName == "Bazz")
    }

    @Test func theSelectionMovesWithTheRenamedNames() {
        let ranges = [NSRange(location: 0, length: 3), NSRange(location: 10, length: 3)]
        #expect(SourceTextCoordinator.moved(NSRange(location: 20, length: 2), past: ranges, by: 5) == NSRange(location: 24, length: 2))
        #expect(SourceTextCoordinator.moved(NSRange(location: 11, length: 0), past: ranges, by: 5) == NSRange(location: 12, length: 5))
        #expect(SourceTextCoordinator.moved(NSRange(location: 0, length: 0), past: ranges, by: 1) == NSRange(location: 0, length: 1))
    }
}
