import CoreGraphics
import SwiftUI
import Testing
@testable import SCADEditor

/// How the editor and the model share a window, and the choice of where
/// renders show.
@Suite("Model split — sharing the window")
struct ModelSplitTests {

    private static let minimum = SplitLayout.minimumLength

    // MARK: The editor's length

    @Test func theEditorTakesItsShare() {
        #expect(SplitLayout.firstLength(available: 1000, fraction: 0.6, minimum: Self.minimum) == 600)
    }

    @Test(arguments: [0.0, 0.05, -3])
    func neitherSideShrinksBelowTheMinimumNearTheStart(_ fraction: Double) {
        #expect(SplitLayout.firstLength(available: 1000, fraction: fraction, minimum: Self.minimum) == Self.minimum)
    }

    @Test(arguments: [1.0, 0.95, 7])
    func neitherSideShrinksBelowTheMinimumNearTheEnd(_ fraction: Double) {
        #expect(SplitLayout.firstLength(available: 1000, fraction: fraction, minimum: Self.minimum) == 1000 - Self.minimum)
    }

    @Test func withNoRoomForBothMinimumsTheSidesShareEvenly() {
        #expect(SplitLayout.firstLength(available: 300, fraction: 0.9, minimum: Self.minimum) == 150)
    }

    @Test(arguments: [0.0, -10])
    func noRoomGivesTheEditorNothing(_ available: CGFloat) {
        #expect(SplitLayout.firstLength(available: available, fraction: 0.6, minimum: Self.minimum) == 0)
    }

    @Test(arguments: [Double.nan, .infinity])
    func aShareThatIsntANumberCountsAsHalf(_ fraction: Double) {
        #expect(SplitLayout.firstLength(available: 1000, fraction: fraction, minimum: Self.minimum) == 500)
    }

    // MARK: Where renders show

    @Test func besideIsTheStandard() {
        #expect(ModelViewPlacement.standard == .beside)
    }

    /// The saved names: renaming a case would forget the user's choice.
    @Test func theSavedNamesStayPut() {
        #expect(ModelViewPlacement.allCases.map(\.rawValue) == ["beside", "below", "window"])
        #expect(ModelViewPlacement.storageKey == "model.placement.v1")
    }

    @Test func eachPlacementHasItsAxis() {
        #expect(ModelViewPlacement.beside.axis == .horizontal)
        #expect(ModelViewPlacement.below.axis == .vertical)
        #expect(ModelViewPlacement.window.axis == nil)
    }

    @Test func anUnknownSavedNameIsNoPlacement() {
        #expect(ModelViewPlacement(rawValue: "own-window") == nil)
        #expect(ModelViewPlacement(rawValue: "") == nil)
    }
}
