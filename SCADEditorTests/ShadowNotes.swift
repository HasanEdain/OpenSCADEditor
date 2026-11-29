import Foundation
import Testing
@testable import SCADEditor

/// The expectation that the editor notes exactly these shadows:
/// `ShadowNotes(["width": 6])`, each name on the line of its inner binding.
/// OpenSCAD gives no message for a shadow, so the fixture can't carry it as
/// `// expect:` (`ENGINEERING_LOCAL.md`). An empty list expects none.
struct ShadowNotes: FixtureExpectation {

    struct Note: Hashable, CustomStringConvertible {
        let name: String
        let line: Int
        var description: String { "\(name) on line \(line)" }
    }

    let notes: Set<Note>

    init(_ notes: [String: Int]) {
        self.notes = Set(notes.map { Note(name: $0.key, line: $0.value) })
    }

    /// Several of one name, each on its line.
    init(_ notes: [(String, Int)]) {
        self.notes = Set(notes.map { Note(name: $0.0, line: $0.1) })
    }

    func check(_ fixture: Fixture, sourceLocation: SourceLocation) {
        let noted = ScopeResolution(fixture.tree, loader: Fixture.loader).notedShadows().compactMap { shadow in
            fixture.source.position(of: shadow.inner.nameRange.start).map { Note(name: shadow.inner.name, line: $0.line) }
        }
        #expect(Set(noted) == notes, "\(fixture.path): noted \(noted.sorted { $0.line < $1.line })",
                sourceLocation: sourceLocation)
    }
}
