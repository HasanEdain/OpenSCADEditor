import Foundation
import Testing

/// Something a fixture can't say about itself, checked by the fixture-run
/// method: for example, which definition a use of a name resolves to
/// (`scope-resolution` adds that one). Each kind of expectation is its own
/// type, so adding one never edits the others.
///
/// An expectation must fail, by recording an issue, when what it points at
/// isn't in the fixture, so an edit that breaks it fails at once.
protocol FixtureExpectation {
    func check(_ fixture: Fixture, sourceLocation: SourceLocation)
}
