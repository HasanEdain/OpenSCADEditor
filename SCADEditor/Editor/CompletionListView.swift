import SwiftUI

/// The completion list: its rows, the chosen one kept in view; a click
/// accepts a row. Empty before it is first shown.
struct CompletionListView: View {

    let session: CompletionSession?
    var accept: (CompletionItem) -> Void = { _ in }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array((session?.items ?? []).enumerated()), id: \.element.id) { index, item in
                        CompletionRow(item: item, isSelected: index == session?.selected)
                            .id(item.id)
                            .onTapGesture { accept(item) }
                    }
                }
            }
            .onChange(of: session?.selected, initial: true) {
                if let item = session?.selectedItem { proxy.scrollTo(item.id) }
            }
        }
        .background(.regularMaterial)
    }

    /// How tall the list is for `count` rows: all of them, up to `visibleRows`.
    static func height(for count: Int) -> CGFloat {
        CGFloat(min(count, visibleRows)) * CompletionRow.height
    }

    static let visibleRows = 8
    static let width: CGFloat = 360
}

private let previewItems = ["cup", "cube", "cylinder", "color", "children", "circle", "concat", "cos", "cross", "ceil"]
    .enumerated().map { index, name in
        CompletionItem(name: name, namespace: BuiltinNames.functions.contains(name) ? .function : .module, isBuiltin: index > 0,
                       origin: index == 0 ? "line 3" : nil, definition: nil)
    }

#Preview("Opened") {
    if let session = CompletionSession(items: Array(previewItems.prefix(3)), wordStart: 0) {
        CompletionListView(session: session)
            .frame(width: CompletionListView.width, height: CompletionListView.height(for: 3))
    }
}

#Preview("Longer than it shows, chosen near the end") {
    if var session = CompletionSession(items: previewItems, wordStart: 0) {
        let _ = session.move(by: 8)
        CompletionListView(session: session)
            .frame(width: CompletionListView.width, height: CompletionListView.height(for: previewItems.count))
    }
}
