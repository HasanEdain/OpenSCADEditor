import SwiftUI

/// Every marker on one line, most severe first, each with its count when it
/// came more than once, and its action: what
/// a badge's "+N" shows.
struct LineMarkerList: View {

    private static let padding: CGFloat = 12
    private static let maximumWidth: CGFloat = 480

    let markers: [LineMarker]

    var body: some View {
        VStack(alignment: .leading) {
            ForEach(markers) { marker in
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: marker.kind.symbolName)
                        .foregroundStyle(Color(nsColor: marker.kind.tint))
                        .accessibilityLabel(marker.kind.label)
                    Text(marker.message)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                    if let count = marker.countText {
                        Text(count)
                            .foregroundStyle(.secondary)
                    }
                    if let action = marker.action {
                        Button(action.title, action: action.perform)
                            .controlSize(.small)
                    }
                }
            }
        }
        .padding(Self.padding)
        .frame(maxWidth: Self.maximumWidth, alignment: .leading)
    }
}

#Preview("Three") {
    LineMarkerList(markers: [
        LineMarker(location: 0, kind: .error, message: "Assertion 'false' failed"),
        LineMarker(location: 4, kind: .warning, message: "Can't read BOSL2/std.scad",
                   action: MarkerAction(title: "Grant access…") {}),
        LineMarker(location: 8, kind: .deprecated, message: "Variable names starting with digits will be removed"),
    ])
}

#Preview("One repeated, echoes apart") {
    LineMarkerList(markers: [
        LineMarker(location: 0, kind: .warning, message: "Ignoring unknown variable \"u\"", count: 100),
        LineMarker(location: 4, kind: .echo, message: "i = 0"),
        LineMarker(location: 4, kind: .echo, message: "i = 1"),
    ])
}

#Preview("Empty") {
    LineMarkerList(markers: [])
}
