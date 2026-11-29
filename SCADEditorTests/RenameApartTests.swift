import Testing
@testable import SCADEditor

/// Renaming a reassigned variable apart at an overwrite: what it renames,
/// what it says changes, and when it refuses.
@Suite("Rename apart — splitting a reassigned variable at an overwrite")
struct RenameApartTests {

    private func resolution(_ text: String) -> (ScopeResolution, SourceText) {
        let source = SourceText(text)
        return (ScopeResolution(Parser.parse(source)), source)
    }

    /// The plan splitting at the assignment to `name` on `line`.
    private func split(_ text: String, at line: Int, name: String = "x",
                       to newName: String = "x_1") throws -> Result<RenamePlan, RenameRefusal> {
        let (resolution, source) = resolution(text)
        let overwrite = try #require(resolution.bindings.first {
            $0.name == name && $0.kind == .assignment && source.position(of: $0.nameRange.start)?.line == line
        })
        return RenamePlan.splitting(at: overwrite.location, to: newName, in: resolution, source: source)
    }

    private func applied(_ text: String, at line: Int) throws -> (String, MeaningChange?) {
        let plan = try split(text, at: line).get()
        return (plan.applied(to: SourceText(text)), plan.change)
    }

    @Test func theEarlierAssignmentAndItsUsesTakeTheNewName() throws {
        let (text, change) = try applied("x = 1;\necho(x);\nx = 2;\necho(x);\n", at: 3)
        #expect(text == "x_1 = 1;\necho(x_1);\nx = 2;\necho(x);\n")
        #expect(change == MeaningChange(lines: [2], valueLine: 1))
    }

    @Test func anOverwriteMadeFromItselfReadsTheEarlierValue() async throws {
        let text = "x = 1;\nx = x + 1;\nassert(x == 2);\ncube(1);\n"
        let (split, change) = try applied(text, at: 2)
        #expect(split == "x_1 = 1;\nx = x_1 + 1;\nassert(x == 2);\ncube(1);\n")
        #expect(change == MeaningChange(lines: [2], valueLine: 1))
        // OpenSCAD reads the `x` in `x + 1` as unknown, so the assert fails; split, it holds.
        let before = await Evaluation.run(Parser.parse(SourceText(text)))
        let after = await Evaluation.run(Parser.parse(SourceText(split)))
        #expect(before.diagnostics.contains { $0.severity == .error })
        #expect(!after.diagnostics.contains { $0.severity == .error })
    }

    @Test func theHistoryIsSplitAtTheOverwriteChosen() throws {
        let text = "x = 1;\na = x;\nx = 2;\nb = x;\nx = 3;\nc = x;\n"
        let (atThird, third) = try applied(text, at: 5)
        #expect(atThird == "x_1 = 1;\na = x_1;\nx_1 = 2;\nb = x_1;\nx = 3;\nc = x;\n")
        #expect(third == MeaningChange(lines: [2, 4], valueLine: 3))
        let (atSecond, second) = try applied(text, at: 3)
        #expect(atSecond == "x_1 = 1;\na = x_1;\nx = 2;\nb = x;\nx = 3;\nc = x;\n")
        #expect(second == MeaningChange(lines: [2], valueLine: 1))
    }

    @Test func aSplitInsideAModuleStaysInIt() throws {
        let text = "x = 9;\nmodule m() {\n  x = 1;\n  echo(x);\n  x = 2;\n}\necho(x);\nm();\n"
        let (split, change) = try applied(text, at: 5)
        #expect(split == "x = 9;\nmodule m() {\n  x_1 = 1;\n  echo(x_1);\n  x = 2;\n}\necho(x);\nm();\n")
        #expect(change?.lines == [4])
    }

    @Test func onlyAnOverwriteSplits() throws {
        #expect(throws: RenameRefusal.notAnOverwrite) { try split("x = 1;\nx = 2;\n", at: 1).get() }
        #expect(throws: RenameRefusal.notAnOverwrite) { try split("x = 1;\necho(x);\n", at: 1).get() }
    }

    @Test func theNewNameMustBeFreeAndAName() throws {
        let text = "x = 1;\nx = 2;\n"
        #expect(throws: RenameRefusal.notAName("1x")) { try split(text, at: 2, to: "1x").get() }
        #expect(throws: RenameRefusal.sameName) { try split(text, at: 2, to: "x").get() }
        #expect(throws: RenameRefusal.alreadyDefined(name: "y", line: 3)) {
            try split("x = 1;\nx = 2;\ny = 3;\n", at: 2, to: "y").get()
        }
    }

    @Test func theSuggestedNameIsOneNoDefinitionHas() {
        #expect(RenamePlan.freeName(splitting: "x", in: resolution("x = 1;\nx = 2;\n").0) == "x_1")
        #expect(RenamePlan.freeName(splitting: "x", in: resolution("x_1 = 0;\nx = 1;\nx = 2;\n").0) == "x_2")
        #expect(RenamePlan.freeName(splitting: "é", in: resolution("é = 1;\né = 2;\n").0) == "é_1")
    }

    @Test func theChangeSaysWhichLinesUseWhichValue() {
        #expect(MeaningChange(lines: [2], valueLine: 1).message == "Line 2 will use the value from line 1")
        #expect(MeaningChange(lines: [2, 3, 4], valueLine: 1).message == "Lines 2, 3 and 4 will use the value from line 1")
        #expect(MeaningChange(lines: [], valueLine: 1).message == "No use changes; the earlier assignments take the new name")
    }
}
