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

    /// Folding a region in view keeps its opening line where it is on
    /// screen: the owner saw the view jump to the comments far above.
    @Test func foldingInTheMiddleKeepsTheLineInPlace() throws {
        let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 700), styleMask: [.titled],
                              backing: .buffered, defer: false)
        let (scrollView, textView) = SourceTextView.makeEditor()
        scrollView.frame = NSRect(x: 0, y: 0, width: 900, height: 700)
        window.contentView = scrollView
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        coordinator.show(LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text)), generation: 1)
        let line = (text as NSString).range(of: "function _gear_skew_inputs(").location
        textView.scrollRangeToVisible(NSRange(location: line, length: 0))
        textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
        func onScreenY() -> CGFloat {
            let rect = textView.firstRect(forCharacterRange: NSRange(location: line, length: 1), actualRange: nil)
            return rect.minY
        }
        let before = onScreenY()
        coordinator.toggleFold(atLine: line)
        let after = onScreenY()
        coordinator.toggleFold(atLine: line)
        let unfolded = onScreenY()
        print("SPEED anchor: the folded line moved \(after - before) pt on screen, \(unfolded - before) after unfolding")
        #expect(coordinator.foldState.isEmpty)
        #expect(abs(after - before) < 1)
        #expect(abs(unfolded - before) < 1)
    }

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
        let folded = coordinator.foldState.folds.count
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
        // Folds hold through scrolling: none open, and no row in view is a hidden line.
        let afterScroll = coordinator.foldState.folds.count
        let hiddenRows = (coordinator.gutter?.rowsInView() ?? []).filter { coordinator.foldState.hides(lineStartingAt: $0.location) }
        print("SPEED folds: \(folded) after Fold All, \(afterScroll) after scrolling; hidden lines among rows in view: \(hiddenRows.count); caret \(textView.selectedRange())")
        #expect(folded == coordinator.foldSpans.count)
        #expect(afterScroll == folded)
        #expect(hiddenRows.isEmpty)
        // What is drawn: a hidden line in the view's offsets must have no layout fragment on screen.
        let layout = try #require(textView.textLayoutManager)
        let content = try #require(layout.textContentManager)
        let shown = try #require(coordinator.visibleOffsets(layout, content))
        let shownText = textView.string as NSString
        var drawnHidden = 0, checked = 0
        var location = shown.lowerBound
        while location < min(shown.upperBound, shownText.length) {
            let line = shownText.lineRange(for: NSRange(location: location, length: 0))
            if coordinator.foldState.hides(lineStartingAt: line.location),
               let start = content.location(content.documentRange.location, offsetBy: line.location),
               let fragment = layout.textLayoutFragment(for: start),
               fragment.rangeInElement.location.compare(start) == .orderedSame {
                checked += 1
                if fragment.layoutFragmentFrame.intersects(textView.visibleRect) { drawnHidden += 1 }
            } else if coordinator.foldState.hides(lineStartingAt: line.location) {
                checked += 1
            }
            location = NSMaxRange(line)
        }
        print("SPEED drawn: \(checked) hidden lines in the view's offsets, \(drawnHidden) of them laid out on screen")
        #expect(drawnHidden == 0)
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
              + "(\(folded) folds); scroll step mean "
              + "\(steps.reduce(.zero, +) / steps.count), longest \(steps.max() ?? .zero); caret move \(caret); unfold all \(unfoldAll)")
    }
}
