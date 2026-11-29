import AppKit
import Testing
@testable import SCADEditor

extension FindPasteboardSuites {

    /// `spike-fold-gutter`, recorded in `Spikes/FoldGutter.md`: on BOSL2's
    /// `gears.scad`, in the editor as the app makes it, what hiding fold lines
    /// costs and does to the caret, find and scrolling, and whether a ruler
    /// gutter works beside a TextKit 2 text view. Each test prints what it
    /// measured and checks only what the record relies on.
    @MainActor
    @Suite("Spike — folding and a gutter on gears.scad", .serialized, .timeLimit(.minutes(2)),
           .enabled(if: PinnedLibrary.allFetched, "the pinned libraries aren't fetched"))
    final class FoldGutterSpikeTests {

        private static let size = NSSize(width: 900, height: 700)
        private let findBefore = NSPasteboard(name: .find).string(forType: .string)

        deinit {
            let find = NSPasteboard(name: .find)
            find.clearContents()
            if let findBefore { find.setString(findBefore, forType: .string) }
        }

        private struct Editor {
            let window: NSWindow
            let scrollView: NSScrollView
            let textView: NSTextView
            let layout: NSTextLayoutManager
            let coordinator: SourceTextCoordinator
            let hidden: HiddenLines
            let folds: [FoldRegion]
        }

        private func editor() throws -> Editor {
            let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled, .resizable],
                                  backing: .buffered, defer: false)
            let (scrollView, textView) = SourceTextView.makeEditor()
            scrollView.frame = NSRect(origin: .zero, size: Self.size)
            window.contentView = scrollView
            KeptAlive.keep(window)
            let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
            coordinator.attach(textView)
            coordinator.update(revision: 0, style: .standard)
            let layout = try #require(textView.textLayoutManager)
            let hidden = HiddenLines(text: textView.string as NSString)
            layout.textContentManager?.delegate = hidden
            layout.textViewportLayoutController.layoutViewport()
            return Editor(window: window, scrollView: scrollView, textView: textView, layout: layout, coordinator: coordinator,
                          hidden: hidden, folds: DocumentAnalysis(text).folds)
        }

        /// Hides `lines` (or shows all, when empty) and lays out again.
        private func hide(_ lines: Set<Int>, in editor: Editor) -> Duration {
            ContinuousClock().measure {
                editor.hidden.lines = lines
                editor.layout.invalidateLayout(for: editor.layout.documentRange)
                editor.layout.textViewportLayoutController.layoutViewport()
            }
        }

        private func allFolded(_ folds: [FoldRegion]) -> Set<Int> {
            folds.reduce(into: Set<Int>()) { $0.formUnion($1.hiddenLines) }
        }

        @Test func foldingEverythingAndBack() throws {
            let editor = try editor()
            let heightBefore = editor.textView.frame.height
            let lines = allFolded(editor.folds)
            let fold = hide(lines, in: editor)
            let heightFolded = editor.textView.frame.height
            let asked = editor.hidden.asked
            // The height is TextKit 2's estimate for what isn't laid out; lay it all out to see the real one.
            let fullLayout = ContinuousClock().measure { editor.layout.ensureLayout(for: editor.layout.documentRange) }
            let laidOutFolded = editor.layout.usageBoundsForTextContainer.height
            let unfold = hide([], in: editor)
            editor.layout.ensureLayout(for: editor.layout.documentRange)
            let laidOutUnfolded = editor.layout.usageBoundsForTextContainer.height
            print("SPIKE fold-all laid out: folded \(laidOutFolded), unfolded \(laidOutUnfolded), full layout \(fullLayout)")
            print("SPIKE fold-all: \(editor.folds.count) regions hide \(lines.count) of \(editor.hidden.line(of: Int.max)) lines; "
                  + "fold \(fold), unfold \(unfold); height \(heightBefore) → \(heightFolded) → \(editor.textView.frame.height); "
                  + "shouldEnumerate asked \(asked) times while folded")
            #expect(!lines.isEmpty)
        }

        @Test func theCaretAroundAFold() throws {
            let editor = try editor()
            let text = editor.textView.string as NSString
            let region = try #require(editor.folds.first { $0.hiddenLines.count >= 3 })
            _ = hide(Set(region.hiddenLines), in: editor)
            let openingEnd = NSMaxRange(text.lineRange(for: NSRange(location: lineStart(region.openingLine, in: text), length: 0))) - 1
            editor.textView.setSelectedRange(NSRange(location: openingEnd, length: 0))
            editor.textView.moveDown(nil)
            let downLine = editor.hidden.line(of: editor.textView.selectedRange().location)
            editor.textView.moveUp(nil)
            let upLine = editor.hidden.line(of: editor.textView.selectedRange().location)
            let inside = lineStart(region.hiddenLines.lowerBound + 1, in: text)
            editor.textView.setSelectedRange(NSRange(location: inside, length: 0))
            let rect = editor.textView.firstRect(forCharacterRange: NSRange(location: inside, length: 0), actualRange: nil)
            print("SPIKE caret: fold opens on line \(region.openingLine), hides \(region.hiddenLines); "
                  + "moveDown from its end lands on line \(downLine), moveUp back on \(upLine); "
                  + "a caret set inside a hidden line has screen rect \(rect)")
        }

        @Test func findAcrossAFold() throws {
            let editor = try editor()
            let lines = allFolded(editor.folds)
            _ = hide(lines, in: editor)
            let find = NSPasteboard(name: .find)
            find.clearContents()
            find.setString("module", forType: .string)
            let item = NSMenuItem()
            item.tag = NSTextFinder.Action.showFindInterface.rawValue
            editor.textView.performTextFinderAction(item)
            item.tag = NSTextFinder.Action.selectAll.rawValue
            editor.textView.performTextFinderAction(item)
            let selected = editor.textView.selectedRanges.map(\.rangeValue)
            let inHidden = selected.filter { lines.contains(editor.hidden.line(of: $0.location)) }.count
            print("SPIKE find: Select All of \"module\" with every fold closed selects \(selected.count) matches, "
                  + "\(inHidden) of them on hidden lines")
        }

        /// `spike-find-in-folds`: what text the find bar is given to search
        /// with folds closed. The text view is the finder's client, though Swift
        /// doesn't see it declare `NSTextFinderClient`; asked at run time.
        @Test func whatTheFinderSearchesWhileFolded() throws {
            let editor = try editor()
            let lines = allFolded(editor.folds)
            _ = hide(lines, in: editor)
            let view: NSObject = editor.textView
            let full = (editor.textView.string as NSString).length
            let conforms = view.conforms(to: NSTextFinderClient.self)
            let lengthSelector = NSSelectorFromString("stringLength")
            let stringSelector = NSSelectorFromString("string")
            let length = view.responds(to: lengthSelector) ? (view.value(forKey: "stringLength") as? Int) : nil
            let clientString = view.responds(to: stringSelector) ? (view.value(forKey: "string") as? String) : nil
            let piecewise = view.responds(to: NSSelectorFromString("stringAtIndex:effectiveRange:endsWithSearchBoundary:"))
            let visible = (view.value(forKey: "visibleCharacterRanges") as? [NSValue])?.map { $0.rangeValue } ?? []
            let visibleLength = visible.reduce(0) { $0 + $1.length }
            print("SPIKE finder client: conforms \(conforms); text \(full); string \(clientString.map { ($0 as NSString).length }.map(String.init) ?? "none"); "
                  + "stringLength \(length.map(String.init) ?? "none"); piecewise \(piecewise); "
                  + "visible ranges \(visible.count) covering \(visibleLength); \(lines.count) lines hidden")
        }

        /// `spike-find-in-folds`: a finder of our own, with a client handing it
        /// the whole text, run against the real editor (its fold handling, not
        /// the spike's `HiddenLines`): does Find Next reach a hidden line, and
        /// does Select All select without opening folds?
        @Test func aFinderOfOurOwnReachesFoldedText() throws {
            let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
            let window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled],
                                  backing: .buffered, defer: false)
            KeptAlive.keep(window)
            let (scrollView, textView) = SourceTextView.makeEditor()
            scrollView.frame = NSRect(origin: .zero, size: Self.size)
            window.contentView = scrollView
            let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
            coordinator.attach(textView)
            coordinator.update(revision: 0, style: .standard)
            coordinator.show(LiveTokens(SourceText(text)).named(by: DocumentAnalysis(text)), generation: 1)
            coordinator.perform(.foldAll)
            let folded = coordinator.foldState.folds.count
            let client = EditorFindClient(textView: textView)
            let finder = NSTextFinder()
            finder.client = client
            finder.findBarContainer = scrollView
            KeptAlive.keep(finder)
            KeptAlive.keep(client)
            let find = NSPasteboard(name: .find)
            find.clearContents()
            find.setString("positional", forType: .string)
            textView.setSelectedRange(NSRange(location: 0, length: 0))
            finder.performAction(.showFindInterface)
            // Every match, and those on hidden lines.
            let all = (text as NSString)
            var matches: [Int] = [], at = 0
            while true {
                let found = all.range(of: "positional", range: NSRange(location: at, length: all.length - at))
                guard found.location != NSNotFound else { break }
                matches.append(found.location)
                at = NSMaxRange(found)
            }
            let hiddenMatches = matches.filter { coordinator.foldState.hides(lineStartingAt: all.lineRange(for: NSRange(location: $0, length: 0)).location) }
            finder.performAction(.nextMatch)
            let first = textView.selectedRange()
            var steps: [String] = []
            for _ in 0 ..< 4 {
                let before = coordinator.foldState.folds.count
                finder.performAction(.nextMatch)
                let landed = textView.selectedRange()
                let wasHidden = hiddenMatches.contains(landed.location)
                let onScreen = textView.firstRect(forCharacterRange: landed, actualRange: nil).height > 0
                steps.append("\(landed.location)\(wasHidden ? " (hidden)" : ""): opened \(before - coordinator.foldState.folds.count), shown \(onScreen)")
            }
            print("SPIKE own finder steps: " + steps.joined(separator: "; "))
            let openedByNext = folded - coordinator.foldState.folds.count
            coordinator.perform(.foldAll)
            textView.setSelectedRange(NSRange(location: 0, length: 0))
            let foldedAgain = coordinator.foldState.folds.count
            finder.performAction(.selectAll)
            let selectedAll = textView.selectedRanges.count
            let openedBySelectAll = foldedAgain - coordinator.foldState.folds.count
            print("SPIKE own finder: \(matches.count) matches of \"positional\", \(hiddenMatches.count) on hidden lines; "
                  + "Find Next selected \(first) (first match \(matches.first ?? -1)), opening \(openedByNext) of \(folded) folds; "
                  + "Select All selected \(selectedAll), opening \(openedBySelectAll) folds")
        }

        @Test func scrollingWhileFolded() throws {
            let editor = try editor()
            _ = hide(allFolded(editor.folds), in: editor)
            let height = editor.textView.frame.height
            let clock = ContinuousClock()
            var times: [Duration] = []
            for step in 1 ... 20 {
                times.append(clock.measure {
                    editor.textView.scroll(NSPoint(x: 0, y: height * CGFloat(step) / 20))
                    editor.layout.textViewportLayoutController.layoutViewport()
                })
            }
            let visible = editor.layout.textViewportLayoutController.viewportRange
            print("SPIKE scroll folded: step mean \(times.reduce(.zero, +) / times.count), longest \(times.max() ?? .zero); "
                  + "viewport at the end \(visible.map { "\($0)" } ?? "none")")
        }

        @Test func aRulerGutterBesideTheTextView() throws {
            let editor = try editor()
            let ruler = CountingRuler(scrollView: editor.scrollView, orientation: .verticalRuler)
            ruler.clientView = editor.textView
            ruler.ruleThickness = 40
            editor.scrollView.verticalRulerView = ruler
            editor.scrollView.hasVerticalRuler = true
            editor.scrollView.rulersVisible = true
            editor.scrollView.tile()
            editor.layout.textViewportLayoutController.layoutViewport()
            // Offscreen windows don't draw; draw into a bitmap, as the window would.
            func draw() {
                guard let bitmap = ruler.bitmapImageRepForCachingDisplay(in: ruler.bounds) else { return }
                ruler.cacheDisplay(in: ruler.bounds, to: bitmap)
            }
            draw()
            let drawsBefore = ruler.draws
            editor.textView.scroll(NSPoint(x: 0, y: 2_000))
            draw()
            print("SPIKE ruler layout: clip view frame \(editor.scrollView.contentView.frame), "
                  + "visible rect \(editor.textView.visibleRect.origin)")
            let stillTextKit2 = editor.textView.textLayoutManager != nil
            // The rows in view, as a gutter would draw them.
            var rows = 0
            let clock = ContinuousClock()
            let enumerate = clock.measure {
                guard let viewport = editor.layout.textViewportLayoutController.viewportRange else { return }
                editor.layout.enumerateTextLayoutFragments(from: viewport.location, options: [.ensuresLayout]) { fragment in
                    rows += 1
                    return fragment.rangeInElement.location.compare(viewport.endLocation) == .orderedAscending
                }
            }
            print("SPIKE ruler: frame \(ruler.frame), text view frame \(editor.textView.frame.origin); draws \(drawsBefore) then "
                  + "\(ruler.draws) after a scroll, last band \(ruler.lastRect); still TextKit 2: \(stillTextKit2); "
                  + "\(rows) rows in view enumerated in \(enumerate)")
            #expect(stillTextKit2)
        }

        private func lineStart(_ line: Int, in text: NSString) -> Int {
            var start = 0, current = 1
            text.enumerateSubstrings(in: NSRange(location: 0, length: text.length),
                                     options: [.byLines, .substringNotRequired]) { _, range, _, stop in
                if current == line { start = range.location; stop.pointee = true }
                current += 1
            }
            return start
        }
    }
}
