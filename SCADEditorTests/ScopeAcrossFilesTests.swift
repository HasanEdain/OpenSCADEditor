import Foundation
import Testing
@testable import SCADEditor

/// `include` and `use` in scope resolution, each case as OpenSCAD 2026.10.31
/// behaved when run.
@Suite("Scope across files — include and use as OpenSCAD does them")
struct ScopeAcrossFilesTests {

    /// Where the use of `name` on `line` of `path` resolves: `file:line`.
    private func target(_ resolution: ScopeResolution, _ name: String, _ namespace: Namespace,
                        usedOn line: Int, in path: String = "/m/a.scad") -> String? {
        guard let tree = resolution.trees[SourceFileID(URL(filePath: path))],
              let use = resolution.uses.first(where: {
                  $0.name == name && $0.namespace == namespace && $0.location.file == tree.source.file
                      && tree.source.position(of: $0.range.start)?.line == line }) else { return nil }
        guard case .binding(let location) = use.resolution,
              let bound = resolution.trees[location.file]?.source.position(of: location.range.start) else {
            return "\(use.resolution)"
        }
        return "\(location.file.name):\(bound.line)"
    }

    // MARK: include

    @Test func anIncludeBringsInEverything() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "include <lib/c.scad>\necho(x, f());\nm();",
            "/m/lib/c.scad": "x = 1;\nfunction f() = x;\nmodule m() {}",
        ])
        let resolution = files.resolve("/m/a.scad")
        #expect(target(resolution, "x", .variable, usedOn: 2) == "c.scad:1")
        #expect(target(resolution, "f", .function, usedOn: 2) == "c.scad:2")
        #expect(target(resolution, "m", .module, usedOn: 3) == "c.scad:3")
        #expect(files.warnings("/m/a.scad").isEmpty)
        #expect(resolution.references.map(\.status) == [.loaded(SourceFileID(URL(filePath: "/m/lib/c.scad")))])
    }

    @Test func anIncludedAssignmentMergesLastWins() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "x = 0;\ninclude <sub/c.scad>\necho(x);",
            "/m/sub/c.scad": "x = 1;",
        ])
        #expect(target(files.resolve("/m/a.scad"), "x", .variable, usedOn: 3) == "c.scad:1")
        #expect(files.warnings("/m/a.scad") == [
            "sub/c.scad:1: \"x\" was assigned on line 1 of \"a.scad\" but was overwritten",
        ])
    }

    @Test func anOverwriteOfAnIncludedFilesAssignmentIsNotReported() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "include <c.scad>\nx = 3;\nx = 4;",
            "/m/c.scad": "x = 1;",
        ])
        #expect(files.warnings("/m/a.scad").isEmpty)
    }

    @Test func anOverwriteWithinAnIncludedFileNamesIt() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "include <sub/f.scad>",
            "/m/sub/f.scad": "x = 1;\nx = 2;",
            "/lib/g.scad": "y = 1;\ny = 2;",
            "/m/b.scad": "include <../lib/g.scad>",
        ])
        #expect(files.warnings("/m/a.scad") == [
            "sub/f.scad:2: \"x\" was assigned on line 1 of \"sub/f.scad\" but was overwritten",
        ])
        #expect(files.warnings("/m/b.scad") == [
            "../lib/g.scad:2: \"y\" was assigned on line 1 of \"../lib/g.scad\" but was overwritten",
        ])
    }

    @Test func anIncludeInAModuleIsLocalToIt() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "module m() {\n include <c.scad>\n echo(x);\n}\necho(x);",
            "/m/c.scad": "x = 1;",
        ])
        let resolution = files.resolve("/m/a.scad")
        #expect(target(resolution, "x", .variable, usedOn: 3) == "c.scad:1")
        #expect(files.warnings("/m/a.scad") == ["a.scad:5: Ignoring unknown variable \"x\""])
    }

    /// Unknown names are reported in the document's own file only; another
    /// file's code may never run, and isn't the user's to fix.
    @Test func unknownNamesAreReportedInTheDocumentOnly() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "include <c.scad>\necho(u);",
            "/m/c.scad": "guard = is_undef(SETTING) || !SETTING;\nfunction f() = missing();\nx = 1;\nx = 2;",
        ])
        #expect(files.warnings("/m/a.scad") == [
            "a.scad:2: Ignoring unknown variable \"u\"",
            "c.scad:4: \"x\" was assigned on line 3 of \"c.scad\" but was overwritten",
        ])
    }

    /// OpenSCAD's include is textual, so it may stand as a statement's child.
    @Test func anIncludeMayBeAChild() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "if (true) include <w.scad>\nif (true) include <nope.scad>",
            "/m/w.scad": "m(k);\nmodule m(s) {}\nk = 1;",
        ])
        let resolution = files.resolve("/m/a.scad")
        #expect(target(resolution, "m", .module, usedOn: 1, in: "/m/w.scad") == "w.scad:2")
        #expect(files.warnings("/m/a.scad") == ["a.scad:2: Can't find include file 'nope.scad'."])
    }

    @Test func aFileIncludingItselfIsIncludedOnceMore() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "include <e.scad>",
            "/m/e.scad": "w = 1;\ninclude <e.scad>",
        ])
        #expect(files.warnings("/m/a.scad") == ["e.scad:2: Can't find include file 'e.scad'."])
        let selfIncluding = MemoryLoader(files: ["/m/s.scad": "include <s.scad>\nz = 1;"])
        #expect(selfIncluding.warnings("/m/s.scad") == [
            "s.scad:1: Can't find include file 's.scad'.",
        ])
    }

    // MARK: use

    @Test func aUseBringsInFunctionsAndModulesOnly() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <lib.scad>\necho(f(), v);\nm();",
            "/m/lib.scad": "v = 1;\nfunction f() = v;\nmodule m() {}",
        ])
        let resolution = files.resolve("/m/a.scad")
        #expect(target(resolution, "f", .function, usedOn: 2) == "lib.scad:2")
        #expect(target(resolution, "m", .module, usedOn: 3) == "lib.scad:3")
        #expect(target(resolution, "v", .variable, usedOn: 2, in: "/m/lib.scad") == "lib.scad:1")
        #expect(files.warnings("/m/a.scad") == ["a.scad:2: Ignoring unknown variable \"v\""])
    }

    @Test func localDefinitionsWinAndALaterUseWins() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <p.scad>\nuse <q.scad>\necho(f(), g());\nfunction g() = 0;",
            "/m/p.scad": "function f() = 1;\nfunction g() = 1;",
            "/m/q.scad": "function f() = 2;",
        ])
        let resolution = files.resolve("/m/a.scad")
        #expect(target(resolution, "f", .function, usedOn: 3) == "q.scad:1")
        #expect(target(resolution, "g", .function, usedOn: 3) == "a.scad:4")
    }

    @Test func aUseIsNotTransitiveButItsIncludesComeAlong() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <b.scad>\necho(f(), g(), h());",
            "/m/b.scad": "use <c.scad>\ninclude <d.scad>\nfunction f() = g();",
            "/m/c.scad": "function g() = 1;",
            "/m/d.scad": "function h() = 2;",
        ])
        let resolution = files.resolve("/m/a.scad")
        #expect(target(resolution, "g", .function, usedOn: 3, in: "/m/b.scad") == "c.scad:1")
        #expect(target(resolution, "h", .function, usedOn: 2) == "d.scad:1")
        #expect(files.warnings("/m/a.scad") == ["a.scad:2: Ignoring unknown function 'g'"])
    }

    @Test func aUsedFilesOwnMessages() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <sub/f.scad>",
            "/m/sub/f.scad": "x = 1;\nx = 2;\nfunction k() = unknown;",
            "/m/j.scad": "use <u.scad>",
            "/m/u.scad": "x = 1;\ninclude <v.scad>",
            "/m/v.scad": "x = 2;",
        ])
        // Its overwrites are found when it is read; its unknown names only if run.
        #expect(files.warnings("/m/a.scad") == [
            "sub/f.scad:2: \"x\" was assigned on line 1 of \"sub/f.scad\" but was overwritten",
        ])
        #expect(files.warnings("/m/j.scad").isEmpty)
    }

    @Test func aFileUsingItselfOrACycleAddsNothingAgain() {
        let files = MemoryLoader(files: [
            "/m/a.scad": "use <a.scad>\nuse <b.scad>\nfunction f() = 1;\necho(f(), g());",
            "/m/b.scad": "use <a.scad>\nfunction g() = f();",
        ])
        let resolution = files.resolve("/m/a.scad")
        #expect(target(resolution, "f", .function, usedOn: 4) == "a.scad:3")
        #expect(target(resolution, "g", .function, usedOn: 4) == "b.scad:2")
    }

    // MARK: Files that can't be read

    @Test func missingFilesAreReportedAsOpenSCADReportsThem() {
        let files = MemoryLoader(files: ["/m/a.scad": "use <nothere.scad>\ninclude <gone.scad>\nm();"])
        #expect(files.warnings("/m/a.scad") == [
            "a.scad:1: Can't open library 'nothere.scad'.",
            "a.scad:2: Can't find include file 'gone.scad'.",
            "a.scad:3: Ignoring unknown module 'm'",
        ])
    }

    @Test func anUnreadFileMayDefineWhatItCouldSupply() {
        let text = "use <u.scad>\ninclude <i.scad>\necho(v, f());\nm();"
        let locked = MemoryLoader(files: ["/m/a.scad": text], locked: ["/m/i.scad", "/m/u.scad"])
        #expect(locked.warnings("/m/a.scad").isEmpty)
        let usedOnly = MemoryLoader(files: ["/m/a.scad": "use <u.scad>\necho(v, f());", "/m/u.scad": ""])
        #expect(usedOnly.warnings("/m/a.scad") == [
            "a.scad:2: Ignoring unknown variable \"v\"",
            "a.scad:2: Ignoring unknown function 'f'",
        ])
        let unread = MemoryLoader(files: ["/m/a.scad": "use <u.scad>\necho(v, f());"], locked: ["/m/u.scad"])
        #expect(unread.warnings("/m/a.scad") == ["a.scad:2: Ignoring unknown variable \"v\""])
        let tree = Parser.parse(SourceText(text))
        #expect(ScopeResolution(tree).warnings().isEmpty)
        #expect(ScopeResolution(tree).references.map(\.status) == [.notLoaded, .notLoaded])
    }

    // MARK: Naming another file

    @Test func anotherFileIsNamedFromTheDocumentsFolder() {
        let document = SourceFileID(URL(filePath: "/m/doc/p.scad"))
        #expect(SourceFileID(URL(filePath: "/m/doc/sub/c.scad")).path(from: document) == "sub/c.scad")
        #expect(SourceFileID(URL(filePath: "/m/lib/f.scad")).path(from: document) == "../lib/f.scad")
        #expect(document.path(from: document) == "p.scad")
        #expect(SourceFileID(URL(filePath: "/x/y.scad")).path(from: .unsaved) == "y.scad")
        #expect(SourceFileID.unsaved.path(from: document) == "untitled")
    }
}
