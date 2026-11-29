import SwiftUI

/// One row of the completion list: the name, then what it is and where it
/// is defined, `module · line 12` or `function · built-in`.
struct CompletionRow: View {

    let item: CompletionItem
    let isSelected: Bool

    var body: some View {
        HStack(spacing: Self.spacing) {
            Text(item.name)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(isSelected ? Color(nsColor: .selectedMenuItemTextColor) : Color(nsColor: .labelColor))
            Spacer(minLength: Self.spacing)
            Text(detail)
                .font(.caption)
                .foregroundStyle(isSelected ? Color(nsColor: .selectedMenuItemTextColor) : Color(nsColor: .secondaryLabelColor))
        }
        .padding(.horizontal, Self.spacing)
        .frame(height: Self.height)
        .background(isSelected ? Color(nsColor: .selectedContentBackgroundColor) : Color.clear)
        .contentShape(Rectangle())
    }

    private var detail: String {
        let kind = switch item.namespace {
        case .module: "module"
        case .function: "function"
        case .variable: "variable"
        }
        return "\(kind) · \(item.origin ?? "built-in")"
    }

    static let height: CGFloat = 22
    private static let spacing: CGFloat = 8
}

#Preview("Yours, chosen") {
    CompletionRow(item: CompletionItem(name: "cup", namespace: .module, isBuiltin: false, origin: "line 12", definition: nil),
                  isSelected: true)
        .frame(width: 320)
}

#Preview("Built-in") {
    CompletionRow(item: CompletionItem(name: "cube", namespace: .module, isBuiltin: true, origin: nil, definition: nil),
                  isSelected: false)
        .frame(width: 320)
}

#Preview("From a used file") {
    CompletionRow(item: CompletionItem(name: "gear", namespace: .module, isBuiltin: false, origin: "gears.scad:412",
                                       definition: nil), isSelected: false)
        .frame(width: 320)
}
