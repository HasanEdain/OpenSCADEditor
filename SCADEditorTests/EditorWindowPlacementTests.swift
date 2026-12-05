import CoreGraphics
import Foundation
import Testing
@testable import SCADEditor

/// Where an editor window opens, and the frames kept for it.
@Suite("Editor windows — where they open")
struct EditorWindowPlacementTests {

    /// A 1440×875 usable area, as on a laptop with the menu bar and Dock taken off.
    private static let screen = CGRect(x: 0, y: 25, width: 1440, height: 875)
    private static let second = CGRect(x: 1440, y: 0, width: 1920, height: 1055)
    private static let window = CGRect(x: 100, y: 300, width: 800, height: 500)
    private static let step = EditorWindowPlacement.step

    private static func place(saved: CGRect? = nil, foremost: CGRect? = nil, last: CGRect? = nil,
                              screens: [CGRect] = [screen]) -> EditorWindowPlacement? {
        EditorWindowPlacement.place(saved: saved, foremost: foremost, last: last, screens: screens)
    }

    // MARK: A file's own frame

    @Test func aFileOpensWhereItWasEvenWithAnotherWindowOpen() {
        let saved = CGRect(x: 500, y: 200, width: 600, height: 400)
        #expect(Self.place(saved: saved, foremost: Self.window) == EditorWindowPlacement(frame: saved, rule: .saved))
    }

    @Test func aFrameOnADisplayNoLongerAttachedOpensAsANewWindowDoes() {
        let onSecond = CGRect(x: 2000, y: 300, width: 800, height: 500)
        #expect(Self.place(saved: onSecond, foremost: Self.window)?.rule == .cascade)
        #expect(Self.place(saved: onSecond, foremost: Self.window, screens: [Self.screen, Self.second])?.rule == .saved)
    }

    @Test func aFrameWhoseTitleBarIsOffScreenIsntUsed() {
        // Its body overlaps the screen, but its title bar is above it.
        let titleBarAbove = CGRect(x: 100, y: 500, width: 800, height: 500)
        #expect(Self.place(saved: titleBarAbove) == nil)
    }

    @Test(arguments: [CGRect(x: 0, y: 0, width: 0, height: 400), CGRect(x: 0, y: 0, width: 400, height: -1),
                      CGRect(x: CGFloat.nan, y: 0, width: 400, height: 400),
                      CGRect(x: 0, y: 0, width: CGFloat.infinity, height: 400)])
    func anUnusableSavedFrameIsIgnored(_ frame: CGRect) {
        #expect(Self.place(saved: frame) == nil)
        #expect(Self.place(saved: frame, foremost: Self.window)?.rule == .cascade)
    }

    // MARK: Cascading from the foremost window

    @Test func aNewWindowStepsDownAndRightAtTheForemostsSize() {
        let placed = Self.place(foremost: Self.window)
        #expect(placed == EditorWindowPlacement(frame: Self.window.offsetBy(dx: Self.step, dy: -Self.step), rule: .cascade))
    }

    @Test func pastTheRightEdgeItWrapsToTheTopLeft() {
        let nearRight = CGRect(x: 630, y: 300, width: 800, height: 500)
        let placed = Self.place(foremost: nearRight)
        #expect(placed == EditorWindowPlacement(frame: CGRect(x: 0, y: 400, width: 800, height: 500), rule: .wrapped))
    }

    @Test func pastTheBottomItWrapsToTheTopLeft() {
        let nearBottom = CGRect(x: 100, y: 40, width: 800, height: 500)
        #expect(Self.place(foremost: nearBottom)?.frame == CGRect(x: 0, y: 400, width: 800, height: 500))
    }

    @Test func exactlyAtTheEdgeItStillSteps() {
        // The step lands it flush with the right and bottom edges: still inside.
        let flush = CGRect(x: 1440 - 800 - Self.step, y: 25 + Self.step, width: 800, height: 500)
        #expect(Self.place(foremost: flush)?.rule == .cascade)
    }

    @Test func aWindowFillingTheScreenIsMatched() {
        #expect(Self.place(foremost: Self.screen) == EditorWindowPlacement(frame: Self.screen, rule: .filling))
        let almost = Self.screen.insetBy(dx: 0.25, dy: 0.25)
        #expect(Self.place(foremost: almost)?.rule == .filling)
    }

    @Test func aWindowFillingOnlyTheWidthCascades() {
        let wide = CGRect(x: 0, y: 300, width: 1440, height: 500)
        #expect(Self.place(foremost: wide)?.rule == .wrapped)
    }

    @Test func itCascadesOnTheForemostsOwnScreen() {
        let onSecond = CGRect(x: 1600, y: 300, width: 800, height: 500)
        let placed = Self.place(foremost: onSecond, screens: [Self.screen, Self.second])
        #expect(placed?.frame == onSecond.offsetBy(dx: Self.step, dy: -Self.step))
    }

    @Test func aForemostWindowOnNoScreenPlacesNothing() {
        #expect(Self.place(foremost: CGRect(x: 5000, y: 5000, width: 800, height: 500)) == nil)
        #expect(Self.place(foremost: Self.window, screens: []) == nil)
    }

    // MARK: With no editor window open

    @Test func withNoWindowOpenItTakesTheLastFrame() {
        #expect(Self.place(last: Self.window) == EditorWindowPlacement(frame: Self.window, rule: .last))
        #expect(Self.place(foremost: Self.screen, last: Self.window)?.rule == .filling)
    }

    @Test func withNothingSavedItIsLeftWhereItOpens() {
        #expect(Self.place() == nil)
        #expect(Self.place(last: CGRect(x: 5000, y: 0, width: 800, height: 500)) == nil)
    }

    // MARK: The kept frames

    @Test func aFilesFrameIsKeptAndTheLatestReplacesIt() {
        var frames = EditorFrames()
        frames.remember(Self.window, forPath: "/a.scad")
        let moved = Self.window.offsetBy(dx: 10, dy: 10)
        frames.remember(moved, forPath: "/a.scad")
        #expect(frames.frame(forPath: "/a.scad") == moved)
        #expect(frames.files.count == 1)
        #expect(frames.last == moved)
    }

    @Test func anUnsavedWindowSetsOnlyTheLastFrame() {
        var frames = EditorFrames()
        frames.remember(Self.window, forPath: nil)
        #expect(frames.files.isEmpty)
        #expect(frames.last == Self.window)
    }

    @Test func onlyTheMostRecentFilesAreKept() {
        var frames = EditorFrames()
        for index in 0...EditorFrames.maximumFiles {
            frames.remember(Self.window, forPath: "/\(index).scad")
        }
        #expect(frames.files.count == EditorFrames.maximumFiles)
        #expect(frames.frame(forPath: "/0.scad") == nil)
        #expect(frames.frame(forPath: "/\(EditorFrames.maximumFiles).scad") == Self.window)
    }

    @Test func pathsAreKeptExactlyNonASCIIIncluded() {
        var frames = EditorFrames()
        frames.remember(Self.window, forPath: "/Modèles/Œuf 🥚.scad")
        #expect(frames.frame(forPath: "/Modèles/Œuf 🥚.scad") == Self.window)
        #expect(frames.frame(forPath: "/Modeles/Œuf 🥚.scad") == nil)
    }

    @Test func theFramesSurviveSavingAndLoading() throws {
        let suite = "test.editorFrames.roundTrip"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var frames = EditorFrames()
        frames.remember(Self.window, forPath: "/a.scad")
        frames.save(to: defaults)
        #expect(EditorFrames.load(from: defaults) == frames)
    }

    @Test(arguments: [Data("not json".utf8), Data(#"{"schemaVersion":2,"files":[]}"#.utf8)])
    func unreadableOrNewerFramesStartAfresh(_ data: Data) throws {
        let suite = "test.editorFrames.unreadable"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(data, forKey: EditorFrames.storageKey)
        #expect(EditorFrames.load(from: defaults) == EditorFrames())
    }

    @Test func nothingSavedIsNoFrames() throws {
        let suite = "test.editorFrames.empty"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        #expect(EditorFrames.load(from: defaults) == EditorFrames())
    }
}
