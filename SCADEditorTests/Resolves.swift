import Foundation
import Testing
@testable import SCADEditor

/// The expectation that a use of a name resolves as OpenSCAD resolves it:
/// `Resolves("width", line: 7, to: .definition(line: 6))`. Fails when the
/// use, or the definition, isn't on the line it names.
struct Resolves: FixtureExpectation {

    enum Target {
        /// The definition of the same name on this line.
        case definition(line: Int)
        /// A `$` variable its callers set.
        case dynamic
        /// No definition in the file.
        case unresolved
    }

    let name: String
    let line: Int
    /// Which use of `name` on the line, from 0, left to right.
    let occurrence: Int
    let target: Target

    init(_ name: String, line: Int, occurrence: Int = 0, to target: Target) {
        self.name = name
        self.line = line
        self.occurrence = occurrence
        self.target = target
    }

    func check(_ fixture: Fixture, sourceLocation: SourceLocation) {
        let resolution = ScopeResolution(fixture.tree)
        let onLine = resolution.uses
            .filter { $0.name == name && fixture.source.position(of: $0.range.start)?.line == line }
            .sorted { $0.range.start < $1.range.start }
        guard occurrence < onLine.count else {
            Issue.record("\(fixture.path): no use \(occurrence) of \(name) on line \(line)", sourceLocation: sourceLocation)
            return
        }
        let expected: NameUse.Resolution
        switch target {
        case .dynamic:
            expected = .dynamic
        case .unresolved:
            expected = .unresolved
        case .definition(let definitionLine):
            let candidates = resolution.bindings
                .filter { $0.name == name && fixture.source.position(of: $0.nameRange.start)?.line == definitionLine }
            guard candidates.count == 1, let definition = candidates.first else {
                Issue.record("\(fixture.path): \(candidates.count) definitions of \(name) on line \(definitionLine)",
                             sourceLocation: sourceLocation)
                return
            }
            expected = .binding(definition.nameRange)
        }
        #expect(onLine[occurrence].resolution == expected,
                "\(fixture.path): \(name) on line \(line) resolved to \(onLine[occurrence].resolution)",
                sourceLocation: sourceLocation)
    }
}
