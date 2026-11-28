import AppKit
import Testing
@testable import SCADEditor

/// What scrolling and resizing BOSL2's longest file costs, with and without
/// coloring, printed for comparing (this build's configuration).
@MainActor
@Suite("Large file — scrolling and resizing gears.scad")
struct LargeFileScrollingTests {

    private static let steps = 40
    private static let size = NSSize(width: 900, height: 700)

    private func editor(_ text: String) throws -> (SourceNSTextView, SourceTextCoordinator, NSWindow) {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled, .resizable],
                              backing: .buffered, defer: false)
        let scroll = NSScrollView(frame: NSRect(origin: .zero, size: Self.size))
        scroll.hasVerticalScroller = true
        let textView = SourceNSTextView(usingTextLayoutManager: true)
        textView.frame = scroll.bounds
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        scroll.documentView = textView
        window.contentView = scroll
        let coordinator = SourceTextCoordinator(document: SCADDocument(text: text))
        coordinator.attach(textView)
        coordinator.update(revision: 0, style: .standard)
        try #require(textView.textLayoutManager).textViewportLayoutController.layoutViewport()
        return (textView, coordinator, window)
    }

    /// Scrolls in `steps` jumps through the text, laying out (and coloring)
    /// each; the mean and longest step.
    private func scroll(_ textView: SourceNSTextView, _ coordinator: SourceTextCoordinator) -> (Duration, Duration) {
        let clock = ContinuousClock()
        var times: [Duration] = []
        let height = max(textView.frame.height, Self.size.height * 20)
        for step in 1 ... Self.steps {
            let y = height * CGFloat(step) / CGFloat(Self.steps)
            times.append(clock.measure {
                textView.scroll(NSPoint(x: 0, y: y))
                textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
                coordinator.colorViewport()
                coordinator.placeMarkers()
            })
        }
        return (times.reduce(.zero, +) / times.count, times.max() ?? .zero)
    }

    @Test(.enabled(if: PinnedLibrary.allFetched, "the pinned libraries aren't fetched"),
          arguments: [(false, false), (true, false), (true, true)])
    func scrollingAndResizing(colored: Bool, markers: Bool) async throws {
        let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
        let (textView, coordinator, window) = try editor(text)
        if colored {
            let tokens = LiveTokens(SourceText(coordinator.document.text)).named(by: DocumentAnalysis(coordinator.document.text))
            coordinator.show(tokens, generation: 1)
        }
        if markers {
            // As in the app with the file copied out of BOSL2: its includes aren't found.
            let path = "/m/gears copy.scad"
            let loader = MemoryLoader(files: [path: coordinator.document.text])
            let analysis = await EditorAnalysis.make(SourceText(coordinator.document.text, file: SourceFileID(URL(filePath: path))),
                                                     libraries: LibraryContext(loader: loader, cache: UsedFileCache()))
            coordinator.show(MarkerFeed(generation: 1, markers: analysis.documentMarkers, settling: analysis.settling))
            print("gears.scad: \(analysis.documentMarkers.count) markers on \(Set(coordinator.lineMarkers.groups(in: textView.string as NSString).map(\.lineStart)).count) lines")
        }
        let (mean, longest) = scroll(textView, coordinator)
        let clock = ContinuousClock()
        let resize = clock.measure {
            window.setContentSize(NSSize(width: Self.size.width / 2, height: Self.size.height))
            textView.textLayoutManager?.textViewportLayoutController.layoutViewport()
            coordinator.colorViewport()
            coordinator.placeMarkers()
        }
        print("gears.scad \(colored ? "colored" : "plain"), \(markers ? "markers" : "no markers"): scroll step mean \(mean), longest \(longest); resize \(resize)")
    }

    /// After scrolling into the middle of the file, each badge in view sits
    /// on its own line (its line's fragment, or the row under it), as TextKit
    /// finally laid it out: badges were left where estimated heights put them.
    @Test(.enabled(if: PinnedLibrary.allFetched, "the pinned libraries aren't fetched"))
    func badgesSitOnTheirOwnLinesAfterScrolling() async throws {
        let text = try String(contentsOf: PinnedLibrary.repo.appending(path: "Libraries/BOSL2/gears.scad"), encoding: .utf8)
        let (textView, coordinator, _) = try editor(text)
        let path = "/m/gears copy.scad"
        let loader = MemoryLoader(files: [path: text])
        let analysis = await EditorAnalysis.make(SourceText(text, file: SourceFileID(URL(filePath: path))),
                                                 libraries: LibraryContext(loader: loader, cache: UsedFileCache()))
        coordinator.show(MarkerFeed(generation: 1, markers: analysis.documentMarkers, settling: analysis.settling))
        _ = scroll(textView, coordinator)                       // well into the file
        let layout = try #require(textView.textLayoutManager)
        let content = try #require(layout.textContentManager)
        #expect(!coordinator.markerViews.isEmpty)
        for (lineStart, badge) in coordinator.markerViews {
            let location = try #require(content.location(content.documentRange.location, offsetBy: lineStart))
            let fragment = try #require(layout.textLayoutFragment(for: location))
            let line = fragment.layoutFragmentFrame.offsetBy(dx: 0, dy: textView.textContainerOrigin.y)
            let rows = coordinator.markerRows[lineStart] ?? 0
            #expect(badge.frame.midY >= line.minY && badge.frame.midY <= line.maxY + rows,
                    "line at \(lineStart): badge \(badge.frame), line \(line)")
        }
    }
}
