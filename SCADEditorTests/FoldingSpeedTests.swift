import AppKit
import Testing
@testable import SCADEditor

/// Folding on BOSL2's `gears.scad` in the editor as the app makes it: how
/// long Fold All takes, and a scroll step after it. Prints what it measured
/// (`SPEED …`); the owner saw Fold All stall the window (2026-11-28).
@MainActor
@Suite("Folding speed — gears.scad", .serialized, .timeLimit(.minutes(3)),
       .enabled(if: PinnedLibrary.allFetched, "the pinned libraries aren't fetched"))
struct FoldingSpeedTests {

    @Test func foldAllAndScrollOnGears() throws {
        let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled],
                              backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 900, height: 700)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
        coordinator.show(LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text)), generation: 1)
        let clock = ContinuousClock()
        let spans = clock.measure { _ = coordinator.foldSpans }
        let foldAll = clock.measure { coordinator.perform(.foldAll) }
        let height = textView.frame.height
        var steps: [Duration] = []
        for step in 1 ... 10 {
            steps.append(clock.measure {
                textView.scroll(NSPoint(x: 0, y: height * CGFloat(step) / 10))
                textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
                coordinator.placeMarkers()
                coordinator.colorViewport()
                _ = coordinator.gutter?.rowsInView()
            })
        }
        var parts: [String: Duration] = [:]
        for step in 1 ... 5 {
            textView.scroll(NSPoint(x: 0, y: height * CGFloat(step) / 7))
            parts["layout", default: .zero] += clock.measure { textView.textLayoutManager?.textViewportLayoutController.layoutViewport() }
            parts["markers", default: .zero] += clock.measure { coordinator.placeMarkers() }
            parts["color", default: .zero] += clock.measure { coordinator.colorViewport() }
            parts["rows", default: .zero] += clock.measure { _ = coordinator.gutter?.rowsInView() }
            parts["badges", default: .zero] += clock.measure { _ = coordinator.foldBadges() }
            parts["hides x1000", default: .zero] += clock.measure { for i in 0 ..< 1000 { _ = coordinator.foldState.hides(lineStartingAt: i * 700) } }
        }
        print("SPEED parts over 5 steps: \(parts.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", "))")
        let caret = clock.measure { textView.setSelectedRange(NSRange(location: 100, length: 0)) }
        let unfoldAll = clock.measure { coordinator.perform(.unfoldAll) }
        print("SPEED gears: \(coordinator.foldSpans.count) spans in \(spans); fold all \(foldAll) "
              + "(\(coordinator.foldState.folds.count) folds before unfolding); scroll step mean "
              + "\(steps.reduce(.zero, +) / steps.count), longest \(steps.max() ?? .zero); caret move \(caret); unfold all \(unfoldAll)")
    }
}
