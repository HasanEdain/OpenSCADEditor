import Foundation
import Testing
@testable import SCADEditor

/// The shared fixture-run method (`ENGINEERING_LOCAL.md`). Every run checks
/// what the file itself carries, then each optional expectation:
///
/// - it parses and reprints exactly;
/// - its errors are on exactly the lines marked `// expect: ERROR`;
/// - its asserts pass — a placeholder that `evaluate-values` fills in;
/// - its warnings and deprecations about names are on exactly their marked
///   lines (`evaluate-values` adds the ones evaluation finds);
/// - its geometry matches `Golden/` — a placeholder for `preview-evaluate`.
enum FixtureRun {

    @discardableResult
    static func run(_ path: String, expecting expectations: [any FixtureExpectation] = [],
                    sourceLocation: SourceLocation = #_sourceLocation) throws -> Fixture {
        let fixture = try Fixture(path)
        #expect(fixture.tree.isLossless, "\(path) doesn't reprint exactly", sourceLocation: sourceLocation)
        checkErrors(fixture, sourceLocation: sourceLocation)
        checkAsserts(fixture, sourceLocation: sourceLocation)
        checkWarnings(fixture, sourceLocation: sourceLocation)
        for expectation in expectations {
            expectation.check(fixture, sourceLocation: sourceLocation)
        }
        return fixture
    }

    /// The parser's errors are on exactly the lines marked `ERROR`.
    static func checkErrors(_ fixture: Fixture, sourceLocation: SourceLocation) {
        let reported = Set(fixture.tree.diagnostics.map { ExpectedMessage(kind: .error, line: $0.line) })
        let marked = Set(fixture.expected.filter { $0.kind == .error })
        #expect(reported == marked,
                "\(fixture.path): reported \(reported.sorted { $0.description < $1.description }), marked \(marked)",
                sourceLocation: sourceLocation)
    }

    /// Placeholder: `evaluate-values` evaluates each `assert` and checks it holds.
    static func checkAsserts(_ fixture: Fixture, sourceLocation: SourceLocation) {}

    /// The editor's warnings and deprecations are on exactly the lines marked
    /// `WARNING` and `DEPRECATED`. A `(no line)` marker is a message from
    /// rendering, which the parse doesn't give, so it isn't compared.
    static func checkWarnings(_ fixture: Fixture, sourceLocation: SourceLocation) {
        let warnings = ScopeResolution(fixture.tree).warnings(in: fixture.tree)
        let reported = Set(warnings.map { ExpectedMessage(kind: kind(of: $0.severity), line: $0.line) })
        let marked = Set(fixture.expected.filter { $0.kind != .error && $0.line != nil })
        #expect(reported == marked,
                "\(fixture.path): reported \(reported.sorted { $0.description < $1.description }), marked \(marked)",
                sourceLocation: sourceLocation)
    }

    private static func kind(of severity: Diagnostic.Severity) -> ExpectedMessage.Kind {
        switch severity {
        case .error: .error
        case .warning: .warning
        case .deprecated: .deprecated
        }
    }
}
