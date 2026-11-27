#if DEBUG
import Foundation
import Observation

/// Drives `spike-editor-native`: a document in a TextKit 2 text view,
/// colored, bracket-paired and folded from the parse tree, with each
/// reanalysis timed. Every finding goes into the report.
@Observable
final class EditorSpikeModel {

    /// How many copies of the file `scaleUp` makes, to time a large file.
    static let scaleFactor = 100

    private(set) var report = SpikeReport(fileName: "EditorNative.txt")
    private(set) var analysis = DocumentAnalysis("")
    /// The opening lines of the regions folded now.
    private(set) var folded: Set<Int> = []
    /// Bumped whenever the text view must take `analysis.source.text` as its text.
    private(set) var textVersion = 0
    private(set) var fileName = ""
    private var editTimes: [Duration] = []
    /// Since the last report: how often the text was recolored, and how
    /// many fragments TextKit asked to have colored.
    @ObservationIgnored private var recolors = 0
    @ObservationIgnored private var validations = 0

    /// Every line folding hides now.
    var hiddenLines: Set<Int> {
        Set(analysis.folds.filter { folded.contains($0.openingLine) }.flatMap { Array($0.hiddenLines) })
    }

    func open() {
        guard let url = SpikePanels.chooseFile() else { return }
        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            fileName = url.lastPathComponent
            load(text, named: fileName)
        } catch {
            report.add("FAIL: couldn't read \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    /// Replaces the document with `scaleFactor` copies of itself.
    func scaleUp() {
        let text = Array(repeating: analysis.source.text, count: Self.scaleFactor).joined(separator: "\n")
        load(text, named: "\(fileName) ×\(Self.scaleFactor)")
    }

    /// The text view's text changed: analyse it again, timed.
    func edited(_ text: String) {
        let (result, time) = Self.timed { DocumentAnalysis(text) }
        analysis = result
        editTimes.append(time)
        folded = folded.filter { line in result.folds.contains { $0.openingLine == line } }
    }

    func toggleFold(_ region: FoldRegion) {
        if folded.remove(region.openingLine) == nil { folded.insert(region.openingLine) }
    }

    func noteRecolor() { recolors += 1 }

    func noteValidation() { validations += 1 }

    /// Reports the edits' analysis times, and the recoloring, since the last report.
    func reportEdits() {
        report.add("\(recolors) recolors; TextKit asked for \(validations) fragments' colors")
        recolors = 0
        validations = 0
        guard let longest = editTimes.max() else {
            report.add("No edits yet.")
            return
        }
        let total = editTimes.reduce(Duration.zero, +)
        report.add("\(editTimes.count) edits on \(analysis.source.lineCount) lines: analysis mean "
                   + "\(Self.milliseconds(total / editTimes.count)), longest \(Self.milliseconds(longest))")
        editTimes = []
    }

    private func load(_ text: String, named name: String) {
        let (result, time) = Self.timed { DocumentAnalysis(text) }
        analysis = result
        folded = []
        textVersion += 1
        report.add("Loaded \(name): \(result.source.lineCount) lines, \(result.highlights.spans.count) colored spans, "
                   + "\(result.folds.count) fold regions; analysis \(Self.milliseconds(time))")
    }

    private static func timed<T>(_ work: () -> T) -> (T, Duration) {
        let start = ContinuousClock.now
        let result = work()
        return (result, ContinuousClock.now - start)
    }

    static func milliseconds(_ duration: Duration) -> String {
        duration.formatted(.units(allowed: [.milliseconds], fractionalPart: .show(length: 1)))
    }
}
#endif
