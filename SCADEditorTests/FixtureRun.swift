import Foundation
import Testing
@testable import SCADEditor

/// The shared fixture-run method (`ENGINEERING_LOCAL.md`). Every run checks
/// what the file itself carries, then each optional expectation:
///
/// - it parses and reprints exactly;
/// - its errors are on exactly the lines marked `// expect: ERROR`: the
///   parser's, and the evaluator's, so a failing assert fails the run;
/// - its warnings and deprecations are on exactly their marked lines;
/// - its geometry matches `Golden/` — a placeholder for `preview-evaluate`.
enum FixtureRun {

    @discardableResult
    static func run(_ path: String, expecting expectations: [any FixtureExpectation] = [],
                    sourceLocation: SourceLocation = #_sourceLocation) async throws -> Fixture {
        let fixture = try Fixture(path)
        #expect(fixture.tree.isLossless, "\(path) doesn't reprint exactly", sourceLocation: sourceLocation)
        let evaluation = await Evaluation.run(fixture.tree, loader: Fixture.loader, features: features(of: fixture))
        checkErrors(fixture, evaluation, sourceLocation: sourceLocation)
        checkWarnings(fixture, evaluation, sourceLocation: sourceLocation)
        for expectation in expectations {
            expectation.check(fixture, sourceLocation: sourceLocation)
        }
        return fixture
    }

    /// The parser's and the evaluator's errors are on exactly the lines
    /// marked `ERROR`.
    static func checkErrors(_ fixture: Fixture, _ evaluation: Evaluation, sourceLocation: SourceLocation) {
        let errors = fixture.tree.diagnostics + evaluation.diagnostics.filter { $0.severity == .error }
        let reported = Set(errors.map { ExpectedMessage(kind: .error, line: $0.line) })
        let marked = Set(fixture.expected.filter { $0.kind == .error })
        #expect(reported == marked,
                "\(fixture.path): reported \(errors.map { "\($0.line): \($0.message)" }), marked \(marked)",
                sourceLocation: sourceLocation)
    }

    /// The editor's warnings and deprecations, about names, string escapes
    /// and evaluation, are on exactly the lines marked `WARNING` and
    /// `DEPRECATED`. A `(no line)` marker is a message from rendering, which
    /// the editor doesn't give, so it isn't compared. The files it uses and
    /// includes are read; their own messages are their own fixtures' to mark.
    static func checkWarnings(_ fixture: Fixture, _ evaluation: Evaluation, sourceLocation: SourceLocation) {
        let resolution = ScopeResolution(fixture.tree, loader: Fixture.loader, features: features(of: fixture))
        let warnings = (resolution.warnings() + fixture.tree.escapeWarnings
            + evaluation.diagnostics.filter { $0.severity != .error }).filter { $0.file == fixture.source.file }
        let reported = Set(warnings.map { ExpectedMessage(kind: kind(of: $0.severity), line: $0.line) })
        let marked = Set(fixture.expected.filter { $0.kind != .error && $0.line != nil })
        #expect(reported == marked,
                "\(fixture.path): reported \(warnings.map { "\($0.line): \($0.message)" }), marked \(marked)",
                sourceLocation: sourceLocation)
    }

    /// The experimental features the fixture names (`// features:`), which
    /// its expected results were made with.
    private static func features(of fixture: Fixture) -> Set<String> {
        Set(FixtureFeatures.named(in: fixture.source.text))
    }

    private static func kind(of severity: Diagnostic.Severity) -> ExpectedMessage.Kind {
        switch severity {
        case .error: .error
        case .warning: .warning
        case .deprecated: .deprecated
        }
    }
}
