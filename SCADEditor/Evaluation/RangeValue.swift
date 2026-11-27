import Foundation

/// `[begin : step : end]`, as OpenSCAD 2026.10.31 counts it.
nonisolated struct RangeValue: Equatable {

    /// OpenSCAD's limit on a range's values; a range past it is an error.
    static let maximumCount = Int(UInt32.max)

    let begin: Double
    let step: Double
    let end: Double

    /// How many values the range has: none when it steps away from its end,
    /// one when it starts at its end; `maximumCount` for a zero step or an
    /// infinite bound. The quotient is nudged up one ulp, as OpenSCAD does, so
    /// `[0 : 0.1 : 0.3]` has 4 values though `0.3 / 0.1` falls just short of 3.
    var count: Int {
        if begin.isNaN || step.isNaN || end.isNaN { return 0 }
        if step < 0 ? begin < end : begin > end { return 0 }
        if begin == end || step.isInfinite { return 1 }
        if begin.isInfinite || end.isInfinite || step == 0 { return Self.maximumCount }
        let steps = ((end - begin) / step).nextUp
        return steps >= Double(Self.maximumCount) ? Self.maximumCount : Int(steps) + 1
    }

    /// The values, each `begin + i * step`; `nil` when there are too many.
    var values: [Double]? {
        let count = count
        guard count < Self.maximumCount else { return nil }
        return (0 ..< count).map { begin + Double($0) * step }
    }

    /// What indexing the range gives: OpenSCAD 2026.10.31 indexes its parts,
    /// not its values, so `[1:2:5][1]` is the step, 2.
    var parts: [Double] { [begin, step, end] }
}
