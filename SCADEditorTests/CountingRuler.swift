import AppKit

/// For `spike-fold-gutter`: a vertical ruler that counts its draws and
/// records the band of the client it was asked to draw.
final class CountingRuler: NSRulerView {

    private(set) var draws = 0
    private(set) var lastRect: NSRect = .zero

    override func drawHashMarksAndLabels(in rect: NSRect) {
        draws += 1
        lastRect = rect
    }
}
