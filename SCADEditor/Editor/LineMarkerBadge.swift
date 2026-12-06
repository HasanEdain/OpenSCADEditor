import SwiftUI

/// The marker a line shows, at the end of its text, like Xcode's issue
/// banners: the most severe message's icon and text in a capsule tinted by
/// its kind, with `×N` when it came N times, the whole message on hover; its action's button, if it has
/// one; and "+N" when the line has more, listing them all. On one line it
/// is cut short to fit; on a row of its own (`wraps`) its message wraps.
struct LineMarkerBadge: View {

    private static let tintOpacity = 0.25
    private static let spacing: CGFloat = 6
    private static let horizontalPadding: CGFloat = 8
    /// The badge's text size as a share of its line's height, so a badge
    /// fits its text row instead of spilling into its neighbours'.
    private static let textShareOfHeight: CGFloat = 0.8

    let group: LineMarkerGroup
    /// One line's height: a single-line badge's, and a wrapping one's least.
    let height: CGFloat
    var wraps = false
    @State private var showsAll = false

    var body: some View {
        if let shown = group.shown {
            HStack(spacing: Self.spacing) {
                Image(systemName: shown.kind.symbolName)
                    .foregroundStyle(Color(nsColor: shown.kind.tint))
                Text(shown.message)
                    .lineLimit(wraps ? nil : 1)
                    .truncationMode(.tail)
                    .fixedSize(horizontal: false, vertical: wraps)
                // Apart from the message, so cutting it short never hides the count.
                if let count = shown.countText {
                    Text(count)
                        .foregroundStyle(.secondary)
                        .fixedSize()
                }
                if let action = shown.action {
                    // Part of the badge: its text size, its tint, no bezel. The
                    // title's "…" is Apple's sign that it opens a panel first.
                    Button(action.title, action: action.perform)
                        .buttonStyle(.borderless)
                        .font(.system(size: height * Self.textShareOfHeight, weight: .semibold))
                        .foregroundStyle(Color(nsColor: shown.kind.tint))
                }
                if group.hiddenCount > 0 {
                    moreButton
                }
            }
            .font(.system(size: height * Self.textShareOfHeight))
            .imageScale(.small)
            .padding(.horizontal, Self.horizontalPadding)
            .frame(minHeight: height)
            .background(RoundedRectangle(cornerRadius: height / 2).fill(Color(nsColor: shown.kind.tint).opacity(Self.tintOpacity)))
            .help(group.markers.map(\.summary).joined(separator: "\n"))
        }
    }

    private var moreButton: some View {
        Button("+\(group.hiddenCount)") { showsAll = true }
            .buttonStyle(.borderless)
            .popover(isPresented: $showsAll) { LineMarkerList(markers: group.markers) }
    }
}

private extension LineMarkerBadge {
    static let previewHeight: CGFloat = 17
}

#Preview("An error") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .error, message: "syntax error"),
    ]), height: LineMarkerBadge.previewHeight)
    .padding()
}

#Preview("An echo") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .echo, message: "inner = [76, 56]"),
    ]), height: LineMarkerBadge.previewHeight)
    .padding()
}

#Preview("A warning with an action") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .warning, message: "Can't read BOSL2/std.scad",
                   action: MarkerAction(title: "Grant access…") {}),
    ]), height: LineMarkerBadge.previewHeight)
    .padding()
}

#Preview("Repeated by a loop") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .warning, message: "Ignoring unknown variable \"u\"", count: 100),
    ]), height: LineMarkerBadge.previewHeight)
    .padding()
}

#Preview("Repeated and cut short") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .warning,
                   message: "\"x\" was assigned on line 1 of \"../lib/parts.scad\" but was overwritten", count: 12),
    ]), height: LineMarkerBadge.previewHeight)
    .frame(width: 220)
    .padding()
}

#Preview("Three on one line") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .error, message: "Assertion 'false' failed"),
        LineMarker(location: 4, kind: .warning, message: "Ignoring unknown variable \"u\""),
        LineMarker(location: 8, kind: .deprecated, message: "Variable names starting with digits will be removed"),
    ]), height: LineMarkerBadge.previewHeight)
    .padding()
}

#Preview("Wrapping on its own row") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .warning,
                   message: "\"x\" was assigned on line 1 of \"../lib/parts.scad\" but was overwritten"),
    ]), height: LineMarkerBadge.previewHeight, wraps: true)
    .frame(width: 220)
    .padding()
}

#Preview("Cut short") {
    LineMarkerBadge(group: LineMarkerGroup(lineStart: 0, markers: [
        LineMarker(location: 0, kind: .warning,
                   message: "\"x\" was assigned on line 1 of \"../lib/parts.scad\" but was overwritten"),
    ]), height: LineMarkerBadge.previewHeight)
    .frame(width: 220)
    .padding()
}
