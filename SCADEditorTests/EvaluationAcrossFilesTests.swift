import Foundation
import Testing
@testable import SCADEditor

/// Evaluation across `use` and `include`, each case as OpenSCAD 2026.10.31
/// ran it: messages name the file and line they are in.
@Suite("Evaluation across files — used and included code runs as OpenSCAD runs it")
struct EvaluationAcrossFilesTests {

    private static let library = """
        v = 3;
        function f() = v;
        function g(a = v) = a;
        function bad() = 1 + "a";
        module m() { children(); }
        module fails() { assert(false, "in lib"); }
        echo("lib ran");
        assert(false, "a used file's statements don't run");
        """

    /// The diagnostics from evaluating `path`, as `file:line: message`.
    private func diagnostics(_ path: String, _ files: [String: String]) async -> [String] {
        let loader = MemoryLoader(files: files)
        let tree = Parser.parse(SourceText(files[path] ?? "", file: SourceFileID(URL(filePath: path))))
        return await Evaluation.run(tree, loader: loader).diagnostics.map { "\($0.file.name):\($0.line): \($0.message)" }
    }

    @Test func aUsedFunctionRunsInItsOwnFilesScope() async {
        let document = "use <lib.scad>\nv = 9;\nassert(f() == 3);\nassert(g() == 3);\nm() assert(v == 9);"
        #expect(await diagnostics("/m/doc.scad", ["/m/doc.scad": document, "/m/lib.scad": Self.library]).isEmpty)
    }

    @Test func aUsedFilesMessagesNameIt() async {
        let document = "use <lib.scad>\nx = bad();\nfails();"
        #expect(await diagnostics("/m/doc.scad", ["/m/doc.scad": document, "/m/lib.scad": Self.library]) == [
            "lib.scad:4: undefined operation (number + string)",
            "lib.scad:6: Assertion 'false' failed: \"in lib\"",
        ])
    }

    @Test func anIncludedFileRunsWhereItIsSpliced() async {
        let files = [
            "/m/doc.scad": "z = 2;\ninclude <inc.scad>\nassert(y == 1);",
            "/m/inc.scad": "y = 1;\nassert(z == 2);\nassert(false, \"in inc\");",
        ]
        #expect(await diagnostics("/m/doc.scad", files) == ["inc.scad:3: Assertion 'false' failed: \"in inc\""])
    }

    @Test func anIncludeAsAChildRunsThere() async {
        let files = [
            "/m/doc.scad": "if (false) include <inc.scad>\nif (true) include <inc.scad>",
            "/m/inc.scad": "assert(false, \"ran\");",
        ]
        #expect(await diagnostics("/m/doc.scad", files) == ["inc.scad:1: Assertion 'false' failed: \"ran\""])
    }

    @Test func aUsedModulesIncludedHelperRunsInItsFile() async {
        let files = [
            "/m/doc.scad": "use <lib.scad>\nouter();",
            "/m/lib.scad": "include <parts.scad>\nmodule outer() { inner(); }",
            "/m/parts.scad": "w = 4;\nmodule inner() { assert(w == 5); }",
        ]
        #expect(await diagnostics("/m/doc.scad", files) == ["parts.scad:2: Assertion '(w == 5)' failed"])
    }

    @Test func aFileWithoutALoaderStillRuns() async {
        let tree = Parser.parse(SourceText("use <lib.scad>\nassert(is_undef(v));"))
        #expect(await Evaluation.run(tree).diagnostics.isEmpty)
    }
}
