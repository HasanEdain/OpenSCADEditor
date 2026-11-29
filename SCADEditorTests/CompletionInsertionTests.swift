import Foundation
import Testing
@testable import SCADEditor

/// What accepting a completion inserts, and how its placeholders move.
@Suite("Completion insertion — the call and its placeholders")
struct CompletionInsertionTests {

    private func builtin(_ name: String, _ namespace: Namespace) -> CompletionItem {
        CompletionItem(name: name, namespace: namespace, isBuiltin: true, origin: nil, definition: nil)
    }

    private func placeholders(_ insertion: CompletionInsertion) -> [String] {
        insertion.placeholders.map { (insertion.text as NSString).substring(with: $0) }
    }

    @Test func aVectorFormsPartsAreEachAPlaceholder() {
        let cube = CompletionInsertion.make(for: builtin("cube", .module), resolution: nil, callFollows: false)
        #expect(cube.text == "cube([x, y, z])")
        #expect(placeholders(cube) == ["x", "y", "z"])
        #expect(cube.placeholders.first == NSRange(location: 6, length: 1))
        let square = CompletionInsertion.make(for: builtin("square", .module), resolution: nil, callFollows: false)
        #expect(square.text == "square([x, y])")
    }

    @Test func parametersAreEachAPlaceholder() {
        let cylinder = CompletionInsertion.make(for: builtin("cylinder", .module), resolution: nil, callFollows: false)
        #expect(cylinder.text == "cylinder(h, r1, r2)")
        #expect(placeholders(cylinder) == ["h", "r1", "r2"])
        let pow = CompletionInsertion.make(for: builtin("pow", .function), resolution: nil, callFollows: false)
        #expect(pow.text == "pow(base, exponent)")
    }

    @Test func aCallWithNothingToFillHasNoPlaceholders() {
        let union = CompletionInsertion.make(for: builtin("union", .module), resolution: nil, callFollows: false)
        #expect(union.text == "union()")
        #expect(union.placeholders.isEmpty)
    }

    @Test func aVariableOrACallAlreadyWrittenIsTheNameAlone() {
        #expect(CompletionInsertion.make(for: builtin("PI", .variable), resolution: nil, callFollows: false).text == "PI")
        let written = CompletionInsertion.make(for: builtin("cube", .module), resolution: nil, callFollows: true)
        #expect(written == CompletionInsertion(text: "cube", placeholders: []))
    }

    @Test func yourModuleTakesEveryParameterFromItsDefinition() throws {
        let resolution = ScopeResolution(Parser.parse(SourceText("module box(w, h = 2, d) {}\nbox();")))
        let definition = try #require(resolution.bindings.first { $0.name == "box" })
        let item = CompletionItem(name: "box", namespace: .module, isBuiltin: false, origin: "line 1",
                                  definition: definition.location)
        let box = CompletionInsertion.make(for: item, resolution: resolution, callFollows: false)
        #expect(box.text == "box(w, h, d)")
        #expect(placeholders(box) == ["w", "h", "d"])
        // Without the analysis its parameters are unknown: the name alone.
        #expect(CompletionInsertion.make(for: item, resolution: nil, callFollows: false).text == "box")
    }

    // MARK: Placeholders as the text changes

    private func cube(at location: Int = 10) throws -> Placeholders {
        try #require(Placeholders(CompletionInsertion.make(for: builtin("cube", .module), resolution: nil, callFollows: false),
                                  at: location))
    }

    @Test func tabAndShiftTabGoRoundThem() throws {
        let marks = try cube()
        let x = NSRange(location: 16, length: 1), y = NSRange(location: 19, length: 1), z = NSRange(location: 22, length: 1)
        #expect(marks.next(after: x) == y)
        #expect(marks.next(after: z) == x)                                      // round to the first
        #expect(marks.previous(before: y) == x)
        #expect(marks.previous(before: x) == z)
        #expect(marks.isPlaceholder(y) && !marks.isPlaceholder(NSRange(location: 19, length: 0)))
    }

    @Test func typingOverOneFillsItAndMovesTheRest() throws {
        var marks = try cube()
        marks.textEdited(in: NSRange(location: 16, length: 2), changeInLength: 1)  // x became 10
        #expect(marks.ranges == [NSRange(location: 20, length: 1), NSRange(location: 23, length: 1)])
        #expect(marks.holds(26) && !marks.holds(27))                            // the call grew to its new )
    }

    @Test func anEditBeforeTheCallMovesItAllAndOneAfterNothing() throws {
        var marks = try cube()
        marks.textEdited(in: NSRange(location: 0, length: 3), changeInLength: 3)
        #expect(marks.ranges.first == NSRange(location: 19, length: 1))
        #expect(marks.holds(13) && !marks.holds(12))
        marks.textEdited(in: NSRange(location: 40, length: 1), changeInLength: 1)
        #expect(marks.ranges.first == NSRange(location: 19, length: 1))
    }

    @Test func fillingEveryOneLeavesNone() throws {
        var marks = try cube(at: 0)
        for _ in 0 ..< 3 {
            let first = try #require(marks.ranges.first)
            marks.textEdited(in: NSRange(location: first.location, length: 1), changeInLength: 0)
        }
        #expect(marks.isEmpty)
        #expect(Placeholders(CompletionInsertion(text: "union()", placeholders: []), at: 0) == nil)
    }
}
