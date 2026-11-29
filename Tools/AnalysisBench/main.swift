import Foundation

/// Times each stage of the editor's analysis of one file, built with `-O` by
/// `Tools/analysis-bench.sh`: the app's own sources, so the numbers are a
/// Release build's. Each stage's best of `runs`.
@main
struct AnalysisBench {

    static let runs = 5

    static func main() async {
        guard CommandLine.arguments.count == 2,
              let text = try? String(contentsOfFile: CommandLine.arguments[1], encoding: .utf8) else {
            print("usage: analysis-bench <file.scad>")
            exit(1)
        }
        let source = SourceText(text)
        let tree = Parser.parse(source)
        let resolution = ScopeResolution(tree, loader: nil, cache: nil)
        let pairs = BracketPairs(tree)
        var stages: [(String, Duration)] = [
            ("lex", best { _ = Lexer.tokens(in: source) }),
            ("parse (with lexing)", best { _ = Parser.parse(source) }),
            ("scope resolution", best { _ = ScopeResolution(tree, loader: nil, cache: nil) }),
            ("scope warnings", best { _ = resolution.warnings() }),
            ("shadow notes", best { _ = resolution.notedShadows() }),
            ("escape warnings", best { _ = tree.escapeWarnings }),
            ("highlights", best { _ = SyntaxHighlights(tree, resolution: resolution) }),
            ("bracket pairs", best { _ = BracketPairs(tree) }),
            ("fold regions", best { _ = FoldRegions.regions(in: tree, pairs: pairs) }),
            ("whole analysis", best { _ = DocumentAnalysis(SourceText(text)) }),
        ]
        // A keystroke in the middle, and the worst one: a `/*` opened near the top.
        let live = LiveTokens(source)
        let middle = text.index(text.startIndex, offsetBy: text.count / 2)
        let typed = SourceText(String(text[..<middle]) + "x" + String(text[middle...]))
        let line = text.firstIndex(of: "\n").map(text.index(after:)) ?? text.startIndex
        let opened = SourceText(String(text[..<line]) + "/*" + String(text[line...]))
        stages.append(("live tokens: a key", best { _ = live.updated(to: typed) }))
        stages.append(("live tokens: /* at top", best { _ = live.updated(to: opened) }))
        stages.append(("evaluation", await bestAsync { _ = await Evaluation.run(tree, resolution: resolution) }))
        print("\(source.lineCount) lines, \(source.bytes.count) bytes; best of \(runs)")
        for (name, time) in stages {
            print(name.padding(toLength: 22, withPad: " ", startingAt: 0), milliseconds(time))
        }
    }

    static func best(_ body: () -> Void) -> Duration {
        let clock = ContinuousClock()
        return (0 ..< runs).map { _ in clock.measure(body) }.min() ?? .zero
    }

    static func bestAsync(_ body: () async -> Void) async -> Duration {
        let clock = ContinuousClock()
        var times: [Duration] = []
        for _ in 0 ..< runs {
            let start = clock.now
            await body()
            times.append(clock.now - start)
        }
        return times.min() ?? .zero
    }

    static func milliseconds(_ duration: Duration) -> String {
        let ms = Double(duration.components.seconds) * 1_000 + Double(duration.components.attoseconds) / 1e15
        return String(format: "%7.1f ms", ms)
    }
}
