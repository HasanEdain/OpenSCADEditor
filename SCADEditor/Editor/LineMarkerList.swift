import SwiftUI

/// Every marker on one line, most severe first, each with its action: what
/// a badge's "+N" shows.
struct LineMarkerList: View {

    private static let padding: CGFloat = 12
    private static let maximumWidth: CGFloat = 480

    let markers: [LineMarker]

    var body: some View {
        VStack(alignment: .leading) {
            ForEach(markers) { marker in
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: marker.severity.symbolName)
                        .foregroundStyle(Color(nsColor: marker.severity.tint))
                        .accessibilityLabel(marker.severity.label)
                    Text(marker.message)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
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
        LineMarker(location: 0, severity: .error, message: "Assertion 'false' failed"),
        LineMarker(location: 4, severity: .warning, message: "Can't read BOSL2/std.scad",
                   action: MarkerAction(title: "Grant access…") {}),
        LineMarker(location: 8, severity: .deprecated, message: "Variable names starting with digits will be removed"),
    ])
}

#Preview("Empty") {
    LineMarkerList(markers: [])
}
