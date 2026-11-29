import Foundation
import Testing
@testable import SCADEditor

/// Renaming one definition (`RenamePlan`): every place it is written, and
/// only those, or why it can't be renamed without changing what the file means.
@Suite("Rename — the places, and the refusals")
struct RenamePlanTests {

    /// Renames the `occurrence`-th definition named `name` (counting
    /// definitions only) to `newName`: the renamed text, or the refusal.
    private func rename(_ text: String, _ name: String, occurrence: Int = 0, to newName: String,
                        loader: MemoryLoader? = nil) throws -> Result<String, RenameRefusal> {
        let resolution = loader?.resolve("/m/a.scad") ?? ScopeResolution(Parser.parse(SourceText(text)))
        let source = try #require(resolution.trees[resolution.file]?.source)
        let definitions = resolution.bindings.filter { $0.name == name && $0.location.file == resolution.file }
            .sorted { $0.location.range.start < $1.location.range.start }
        let definition = try #require(definitions[safe: occurrence], "no definition \(occurrence) of \(name)")
        return RenamePlan.make(renaming: definition.location, to: newName, in: resolution, source: source)
            .map { $0.applied(to: source) }
    }

    private func renamed(_ text: String, _ name: String, occurrence: Int = 0, to newName: String) throws -> String? {
        if case .success(let result) = try rename(text, name, occurrence: occurrence, to: newName) { return result }
        return nil
    }

    private func refusal(_ text: String, _ name: String, occurrence: Int = 0, to newName: String,
                         loader: MemoryLoader? = nil) throws -> RenameRefusal? {
        if case .failure(let refusal) = try rename(text, name, occurrence: occurrence, to: newName, loader: loader) { return refusal }
        return nil
    }

    // MARK: What it renames

    @Test func aModuleAndItsCalls() throws {
        #expect(try renamed("module box() {}\nbox();\ntranslate([1, 0, 0]) box();", "box", to: "crate")
            == "module crate() {}\ncrate();\ntranslate([1, 0, 0]) crate();")
    }

    @Test func aVariableEveryAssignmentAndUse() throws {
        #expect(try renamed("x = 1;\necho(x);\nx = 2;\ny = x + 1;", "x", to: "width")
            == "width = 1;\necho(width);\nwidth = 2;\ny = width + 1;")
        // From the first assignment as from the last.
        #expect(try renamed("x = 1;\nx = 2;\necho(x);", "x", occurrence: 1, to: "w") == "w = 1;\nw = 2;\necho(w);")
    }

    @Test func aParameterItsUsesAndItsNamedArguments() throws {
        #expect(try renamed("module box(w) { cube(w); }\nbox(w = 3);\nbox(2);", "w", to: "size")
            == "module box(size) { cube(size); }\nbox(size = 3);\nbox(2);")
    }

    @Test func onlyThatDefinitionNotSameNamedOnesElsewhere() throws {
        let text = "module a(w) { cube(w); }\nmodule b(w) { sphere(w); }\nw = 5;\necho(w);"
        #expect(try renamed(text, "w", to: "size")
            == "module a(size) { cube(size); }\nmodule b(w) { sphere(w); }\nw = 5;\necho(w);")
        #expect(try renamed(text, "w", occurrence: 2, to: "top")
            == "module a(w) { cube(w); }\nmodule b(w) { sphere(w); }\ntop = 5;\necho(top);")
    }

    @Test func loopAndLetVariables() throws {
        #expect(try renamed("for (i = [0:2]) translate([i, 0, 0]) cube(i);", "i", to: "step")
            == "for (step = [0:2]) translate([step, 0, 0]) cube(step);")
        #expect(try renamed("x = let(a = 1, b = a) b;", "a", to: "first") == "x = let(first = 1, b = first) b;")
    }

    @Test func aFunctionAndItsCalls() throws {
        #expect(try renamed("function f(x) = x * 2;\ny = f(f(1));", "f", to: "twice")
            == "function twice(x) = x * 2;\ny = twice(twice(1));")
    }

    @Test func nonASCIIAroundTheNameMovesNothingElse() throws {
        #expect(try renamed("s = \"é😀\"; x = 1; echo(s, x);", "x", to: "longer")
            == "s = \"é😀\"; longer = 1; echo(s, longer);")
    }

    // MARK: What it refuses

    @Test(arguments: ["", "module", "for", "2x", "a b", "x-y", "$x"])
    func aNewNameThatIsntAName(_ newName: String) throws {
        #expect(try refusal("x = 1;", "x", to: newName) == .notAName(newName), "\(newName)")
    }

    /// OpenSCAD 2026.10.31 takes `é = 1; echo(é);` and echoes 1.
    @Test func aNonASCIINameIsAName() throws {
        #expect(try renamed("x = 1;\necho(x);", "x", to: "é") == "é = 1;\necho(é);")
    }

    @Test func theSameName() throws {
        #expect(try refusal("x = 1;", "x", to: "x") == .sameName)
    }

    @Test func aDollarVariable() throws {
        #expect(try refusal("$size = 1;\ncube($size);", "$size", to: "size") == .dollarVariable("$size"))
    }

    @Test func aNameOpenSCADHas() throws {
        #expect(try refusal("module box() {}", "box", to: "cube") == .hidesBuiltin("cube"))
        #expect(try refusal("function f() = 1;", "f", to: "sin") == .hidesBuiltin("sin"))
        #expect(try refusal("x = 1;", "x", to: "PI") == .hidesBuiltin("PI"))
        // A variable may be called what a module is: namespaces are apart.
        #expect(try refusal("x = 1;", "x", to: "cube") == nil)
    }

    @Test func aNameAUsedFileDefines() throws {
        let files = MemoryLoader(files: ["/m/a.scad": "use <lib.scad>\nmodule box() {}", "/m/lib.scad": "module gear() {}"])
        #expect(try refusal("", "box", to: "gear", loader: files) == .definedElsewhere(name: "gear", file: "lib.scad"))
    }

    @Test func aDefinitionAnIncludedFileUses() throws {
        let files = MemoryLoader(files: ["/m/a.scad": "x = 1;\ninclude <b.scad>", "/m/b.scad": "echo(x);"])
        #expect(try refusal("", "x", to: "y", loader: files) == .usedElsewhere(file: "b.scad"))
    }

    @Test func aRenameAParameterWouldCapture() throws {
        // Inside m, x would become m's own y.
        #expect(try refusal("x = 1;\nmodule m(y) {\n  echo(x);\n}", "x", to: "y") == .changesMeaning(name: "y", line: 3))
    }

    @Test func aRenameThatWouldBeShadowed() throws {
        // The parameter y would be hidden, inside m, by the y assigned there.
        #expect(try refusal("module m(x) {\n  y = 2;\n  echo(x);\n}", "x", to: "y") != nil)
    }

    @Test func aNameAlreadyAssignedInTheSameScope() throws {
        #expect(try refusal("a = 1;\nb = 2;\necho(b);", "a", to: "b") == .alreadyDefined(name: "b", line: 2))
        #expect(try refusal("module a() {}\nmodule b() {}", "a", to: "b") == .alreadyDefined(name: "b", line: 2))
    }

    @Test func anUnknownNameWouldBeCaught() throws {
        // `y` means nothing now; after renaming x to y it would mean x.
        #expect(try refusal("x = 1;\necho(y);", "x", to: "y") == .changesMeaning(name: "y", line: 2))
    }

    @Test(arguments: [
        (RenameRefusal.notAName("2x"), "`2x` isn't a name OpenSCAD accepts"),
        (.changesMeaning(name: "y", line: 3), "`y` on line 3 would mean something else"),
        (.alreadyDefined(name: "b", line: 2), "`b` is already defined here, on line 2"),
    ])
    func theRefusalSaysWhy(_ refusal: RenameRefusal, _ message: String) {
        #expect(refusal.message == message)
    }
}
