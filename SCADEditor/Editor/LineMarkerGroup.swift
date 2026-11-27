import Foundation

/// The markers on one line, most severe first: the line shows the first and
/// how many more there are.
struct LineMarkerGroup: Identifiable {
    /// The UTF-16 offset where the line starts: the group's identity.
    let lineStart: Int
    let markers: [LineMarker]

    var id: Int { lineStart }
    var shown: LineMarker? { markers.first }
    var hiddenCount: Int { max(0, markers.count - 1) }
}
