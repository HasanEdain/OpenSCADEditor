import Foundation
import Testing
@testable import SCADEditor

/// The shared fixture-run method (`ENGINEERING_LOCAL.md`). Every run checks
/// what the file itself carries, then each optional expectation:
///
/// - it parses and reprints exactly;
/// - its errors are on exactly the lines marked `// expect: ERROR`: the
///   parser's, and the evaluator's, so a failing assert fails the run
///   (`evaluate-statements` runs the asserts in bodies);
/// - its warnings and deprecations about names are on exactly their marked
///   lines (`evaluate-warnings` adds the ones evaluation finds);
/// - its geometry matches `Golden/` — a placeholder for `preview-evaluate`.
enum FixtureRun {

    @discardableResult
    static func run(_ path: String, expecting expectations: [any FixtureExpectation] = [],
                    sourceLocation: SourceLocation = #_sourceLocation) async throws -> Fixture {
        let fixture = try Fixture(path)
        #expect(fixture.tree.isLossless, "\(path) doesn't reprint exactly", sourceLocation: sourceLocation)
        await checkErrors(fixture, sourceLocation: sourceLocation)
        checkWarnings(fixture, sourceLocation: sourceLocation)
        for expectation in expectations {
            expectation.check(fixture, sourceLocation: sourceLocation)
        }
        return fixture
    }

    /// The parser's and the evaluator's errors are on exactly the lines
    /// marked `ERROR`.
    static func checkErrors(_ fixture: Fixture, sourceLocation: SourceLocation) async {
        let evaluation = await Evaluation.run(fixture.tree)
        let errors = fixture.tree.diagnostics + evaluation.diagnostics.filter { $0.severity == .error }
        let reported = Set(errors.map { ExpectedMessage(kind: .error, line: $0.line) })
        let marked = Set(fixture.expected.filter { $0.kind == .error })
        #expect(reported == marked,
                "\(fixture.path): reported \(errors.map { "\($0.line): \($0.message)" }), marked \(marked)",
                sourceLocation: sourceLocation)
    }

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
