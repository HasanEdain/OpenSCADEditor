import Foundation
import Testing
@testable import SCADEditor

/// A window's live tokens are updated off the main actor, one update at a
/// time, toward its latest text; a result for changed text isn't shown, but
/// the next update starts from it.
@MainActor
@Suite("Live tokenizer — the latest text's tokens, off the main thread")
struct LiveTokenizerTests {

    /// Records each update (its base's text and its text, and whether it ran
    /// on the main thread), holding one until the test lets it finish.
    actor Recorder {
        private(set) var updates: [(base: String?, text: String)] = []
        private(set) var onMainThread: [Bool] = []
        private var held: [String: CheckedContinuation<Void, Never>] = [:]
        private var holding: Set<String> = []

        func hold(_ text: String) { holding.insert(text) }

        func release(_ text: String) {
            holding.remove(text)
            held.removeValue(forKey: text)?.resume()
        }

        func updating(from base: String?, to text: String, onMainThread main: Bool) async {
            updates.append((base, text))
            onMainThread.append(main)
            guard holding.contains(text) else { return }
            await withCheckedContinuation { held[text] = $0 }
        }

        func isHolding(_ text: String) -> Bool { held[text] != nil }
    }

    private static let waitStep = Duration.milliseconds(5)
    private static let waitSteps = 2_000

    /// Whether the caller runs on the main thread. `Thread.isMainThread` is
    /// unavailable from async code, so the update reads it through this
    /// synchronous call.
    private nonisolated static func isOnMainThread() -> Bool { Thread.isMainThread }

    private func tokenizer(_ recorder: Recorder) -> LiveTokenizer {
        LiveTokenizer { @concurrent base, source in
            await recorder.updating(from: base?.source.text, to: source.text, onMainThread: Self.isOnMainThread())
            return base?.updated(to: source) ?? LiveTokens(source)
        }
    }

    /// Waits, a bounded time, until `condition` holds.
    private func wait(until condition: () async -> Bool) async throws {
        for _ in 0 ..< Self.waitSteps {
            if await condition() { return }
            try await Task.sleep(for: Self.waitStep)
        }
        Issue.record("timed out waiting")
    }

    @Test func editsDuringAnUpdateCollapseIntoOneFromItsResult() async throws {
        let recorder = Recorder()
        await recorder.hold("a")
        let tokenizer = tokenizer(recorder)
        tokenizer.textChanged(SourceText("a"))
        try await wait { await recorder.isHolding("a") }
        tokenizer.textChanged(SourceText("ab"))
        tokenizer.textChanged(SourceText("abc"))
        await recorder.release("a")
        try await wait { tokenizer.latest?.source.text == "abc" }
        #expect(await recorder.updates.map(\.text) == ["a", "abc"])
        #expect(await recorder.updates.map(\.base) == [nil, "a"])     // "a" wasn't shown, but was the base
        #expect(tokenizer.latest?.tokens == Lexer.tokens(in: SourceText("abc")))
    }

    @Test func aResultForChangedTextIsNeverShown() async throws {
        let recorder = Recorder()
        await recorder.hold("a")
        await recorder.hold("b")
        let tokenizer = tokenizer(recorder)
        tokenizer.textChanged(SourceText("a"))
        try await wait { await recorder.isHolding("a") }
        tokenizer.textChanged(SourceText("b"))
        await recorder.release("a")
        try await wait { await recorder.isHolding("b") }
        #expect(tokenizer.latest == nil)
        await recorder.release("b")
        try await wait { tokenizer.latest?.source.text == "b" }
        #expect(tokenizer.generation == 1)
    }

    @Test func updatesRunOffTheMainThread() async throws {
        let recorder = Recorder()
        let tokenizer = tokenizer(recorder)
        tokenizer.textChanged(SourceText("cube(1);"))
        try await wait { tokenizer.latest != nil }
        #expect(await recorder.onMainThread == [false])
    }

    @Test func theDefaultUpdateLexesInStep() async throws {
        let tokenizer = LiveTokenizer()
        tokenizer.textChanged(SourceText("x = 1;"))
        try await wait { tokenizer.latest != nil }
        tokenizer.textChanged(SourceText("x = /* 1;"))
        try await wait { tokenizer.latest?.source.text == "x = /* 1;" }
        #expect(tokenizer.latest?.tokens == Lexer.tokens(in: SourceText("x = /* 1;")))
    }
}
