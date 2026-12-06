import Foundation
import Testing
@testable import SCADEditor

/// An unknown name is warned of each time the code naming it runs, as
/// OpenSCAD 2026.10.31 does: in a loop once a pass, in a module once a call,
/// in code that never runs not at all (scope resolution still marks it,
/// once). `$` variables are unknown when no caller sets them and OpenSCAD
/// has no value of its own.
@Suite("Unknown names — warned each time they run", .timeLimit(.minutes(1)))
struct UnknownNameRepeatTests {

    @Test func aVariableInALoopIsWarnedEachPass() async {
        #expect(await Evaluate.diagnostics("for (i = [0 : 2]) echo(u);")
                == Array(repeating: "1: Ignoring unknown variable \"u\"", count: 3))
    }

    /// OpenSCAD evaluates no argument of a function or module it doesn't know.
    @Test func anUnknownCallIsWarnedEachPassWithoutItsArguments() async {
        #expect(await Evaluate.diagnostics("for (i = [0 : 1]) echo(g(u));")
                == Array(repeating: "1: Ignoring unknown function 'g'", count: 2))
        #expect(await Evaluate.diagnostics("for (i = [0 : 1]) nomod(v);")
                == Array(repeating: "1: Ignoring unknown module 'nomod'", count: 2))
    }

    @Test func aModuleCalledTwiceWarnsTwice() async {
        #expect(await Evaluate.diagnostics("module m() echo(w);\nm();\nm();")
                == Array(repeating: "1: Ignoring unknown variable \"w\"", count: 2))
    }

    @Test func codeThatNeverRunsWarnsNothingAsItRuns() async {
        #expect(await Evaluate.diagnostics("if (false) echo(q);\nmodule never() echo(r);").isEmpty)
    }

    @Test func aDollarVariableIsUnknownOnlyWhenNothingSetsIt() async {
        #expect(await Evaluate.diagnostics("module m() echo($zz);\nm($zz = 3);\nm();")
                == ["1: Ignoring unknown variable \"$zz\""])
        #expect(await Evaluate.diagnostics("echo($children);\necho($parent_modules);\necho($preview, $fn, $vpr);")
                == ["1: Ignoring unknown variable \"$children\"", "2: Ignoring unknown variable \"$parent_modules\""])
        #expect(await Evaluate.diagnostics("module m() echo($children);\nm();").isEmpty)
    }

    @Test func aNameIsUndefTestsIsntWarned() async {
        #expect(await Evaluate.diagnostics("for (i = [0 : 1]) echo(is_undef(u), is_undef($zz));").isEmpty)
    }

    /// Marked once, with the count evaluation found.
    @Test func theMarkerCountsEachPass() async {
        let markers = await EditorAnalysis.make(SourceText("for (i = [0 : 9]) echo(u);"), libraries: nil).documentMarkers
        #expect(markers.filter { $0.kind == .warning }.map(\.count) == [10])
    }

    @Test(.enabled(if: GoldenAnswers.openSCADIsPinned, "OpenSCAD \(OpenSCADVersion.required) isn't installed in /Applications"))
    func eachLinesWarningsAndTheirCountsAreOpenSCADs() async throws {
        let program = """
            for (i = [0 : 2]) echo(u);
            for (i = [0 : 1]) echo(g(u));
            for (i = [0 : 1]) nomod(v);
            module m() echo(w, $zz);
            m(); m($zz = 1); m();
            echo($children, $parent_modules, $preview, $fn);
            if (false) echo(q);
            echo(is_undef(u), is_undef($yy));
            """
        let folder = FileManager.default.temporaryDirectory.appending(path: "Unknowns-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "probe.scad")
        try (program + "\n").write(to: file, atomically: true, encoding: .utf8)
        let result = try await ProcessRunner.run(executable: GoldenAnswers.openSCADApp.appending(path: "Contents/MacOS/OpenSCAD"),
                                                 arguments: ["-o", folder.appending(path: "probe.csg").path(percentEncoded: false),
                                                             file.path(percentEncoded: false)])
        let openSCAD = result.output.split(separator: "\n").compactMap { line -> String? in
            guard line.hasPrefix(Self.warningPrefix), let at = line.range(of: Self.inFile, options: .backwards),
                  let number = line.range(of: Self.lineLabel, options: .backwards) else { return nil }
            return "\(line[number.upperBound...]): \(line[line.index(line.startIndex, offsetBy: Self.warningPrefix.count) ..< at.lowerBound])"
        }
        let ours = await Evaluate.diagnostics(program)
        #expect(Self.counted(ours) == Self.counted(openSCAD), "OpenSCAD's log:\n\(result.output)")
    }

    private static let warningPrefix = "WARNING: "
    private static let inFile = " in file "
    private static let lineLabel = ", line "

    /// Each `line: message` with how many times it came.
    private static func counted(_ lines: [String]) -> [String: Int] {
        lines.reduce(into: [:]) { $0[$1, default: 0] += 1 }
    }
}
