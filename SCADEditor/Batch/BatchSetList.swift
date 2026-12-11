import SwiftUI

/// Every set of a set file with a checkbox, in the file's order, a repeated
/// name a row of its own; All and None above them.
struct BatchSetList: View {

    let names: [String]
    @SwiftUI.Binding var chosen: Set<Int>

    private static let height: CGFloat = 160

    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text("Sets").font(.headline)
                Spacer()
                Button("All") { chosen = Set(names.indices) }
                Button("None") { chosen = [] }
            }
            List(names.indices, id: \.self) { index in
                Toggle(names[index], isOn: binding(for: index))
                    .toggleStyle(.checkbox)
            }
            .listStyle(.bordered)
            .frame(height: Self.height)
        }
    }

    private func binding(for index: Int) -> SwiftUI.Binding<Bool> {
        SwiftUI.Binding(get: { chosen.contains(index) },
                set: { isOn in
                    if isOn { chosen.insert(index) } else { chosen.remove(index) }
                })
    }
}

#Preview("All chosen") {
    @Previewable @State var chosen: Set<Int> = [0, 1, 2, 3]
    BatchSetList(names: ["small", "1/8in", "Grande café", "Small"], chosen: $chosen).padding().frame(width: 420)
}

#Preview("Some chosen") {
    @Previewable @State var chosen: Set<Int> = [1]
    BatchSetList(names: ["small", "1/8in", "small"], chosen: $chosen).padding().frame(width: 420)
}
