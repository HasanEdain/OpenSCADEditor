import Foundation

extension DocumentAnalysis {

    /// Whether `current`, the text now, is still the text analysed up to
    /// `offset`: an analysis lags the typing, and its offsets hold only
    /// before the first byte changed since.
    nonisolated func isCurrent(upTo offset: SourceOffset, in current: SourceText) -> Bool {
        let analysed = source.bytes, now = current.bytes
        let limit = min(analysed.count, now.count)
        var same = 0
        while same < limit, analysed[same] == now[same] { same += 1 }
        return offset.utf8 <= same
    }
}
