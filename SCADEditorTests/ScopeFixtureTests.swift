import Foundation
import Testing
@testable import SCADEditor

/// The Scope fixtures, each use checked against how OpenSCAD 2026.10.31
/// resolves it.
@Suite("Scope fixtures — names resolve as OpenSCAD resolves them")
struct ScopeFixtureTests {

    @Test func aParameterShadowsAnOuterVariable() async throws {
        try await FixtureRun.run("Scope/ShadowParameter.scad", expecting: [
            Resolves("width", line: 7, to: .definition(line: 6)),
            Resolves("width", line: 8, to: .definition(line: 6)),
            Resolves("width", line: 12, to: .definition(line: 4)),
            Resolves("part", line: 11, to: .definition(line: 6)),
        ])
    }

    @Test func theLastAssignmentWinsForTheWholeScope() async throws {
        try await FixtureRun.run("Scope/LastAssignmentWins.scad", expecting: [
            Resolves("x", line: 5, to: .definition(line: 6)),
        ])
        try await FixtureRun.run("Scope/LastAssignmentWinsModule.scad", expecting: [
            Resolves("x", line: 5, to: .definition(line: 6)),
            Resolves("x", line: 7, to: .definition(line: 6)),
        ])
    }

    @Test func dollarVariablesComeFromTheCaller() async throws {
        try await FixtureRun.run("Scope/DollarOverride.scad", expecting: [
            Resolves("$fn", line: 7, to: .dynamic),
            Resolves("$fn", line: 18, to: .definition(line: 4)),
            Resolves("expected", line: 12, to: .definition(line: 11)),
        ])
        try await FixtureRun.run("Scope/CustomDollar.scad", expecting: [
            Resolves("$size", line: 5, to: .dynamic),
            Resolves("$size", line: 6, to: .dynamic),
            Resolves("$size", line: 15, to: .unresolved),
            Resolves("box", line: 10, to: .definition(line: 4)),
        ])
    }

    /// The expectation can fail: a wrong answer, and a use or definition that
    /// isn't there, each record an issue.
    @Test func aWrongOrDanglingExpectationFails() async throws {
        try await withKnownIssue {
            try await FixtureRun.run("Scope/ShadowParameter.scad", expecting: [
                Resolves("width", line: 7, to: .definition(line: 4)),
            ])
        }
        try await withKnownIssue {
            try await FixtureRun.run("Scope/ShadowParameter.scad", expecting: [
                Resolves("width", line: 3, to: .definition(line: 4)),
            ])
        }
        try await withKnownIssue {
            try await FixtureRun.run("Scope/ShadowParameter.scad", expecting: [
                Resolves("width", line: 7, to: .definition(line: 5)),
            ])
        }
    }

    @Test func blocksOfIfForAndModulesAreScopes() async throws {
        for (path, inner, outer) in [("Scope/IfScope.scad", 6, 3), ("Scope/ForScope.scad", 6, 3),
                                     ("Scope/ModuleScope.scad", 6, 3)] {
            try await FixtureRun.run(path, expecting: [
                Resolves("x", line: inner + 1, to: .definition(line: inner)),
                Resolves("x", line: 11 + (path.hasSuffix("ModuleScope.scad") ? 1 : 0), to: .definition(line: outer)),
            ])
        }
        try await FixtureRun.run("Scope/ForScope.scad", expecting: [
            Resolves("i", line: 6, to: .definition(line: 5)),
        ])
    }
}
