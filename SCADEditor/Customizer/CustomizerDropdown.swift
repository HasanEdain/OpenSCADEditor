import SwiftUI

/// One of a dropdown's options, shown by its label.
struct CustomizerDropdown: View {

    let options: [CustomizerParameter.Option]
    let value: CustomizerParameter.Value
    /// Called with the value chosen; `nil` while it can't change the file.
    var change: ((CustomizerParameter.Value) -> Void)?

    var body: some View {
        Picker("Value", selection: SwiftUI.Binding(get: { selected }, set: { index in
            if let option = options[safe: index] { change?(option.value) }
        })) {
            ForEach(options.indices, id: \.self) { index in
                Text(options[safe: index]?.name ?? "").tag(index)
            }
        }
        .labelsHidden()
        .disabled(change == nil)
    }

    /// The option holding the value; the first when none does.
    private var selected: Int {
        options.firstIndex { $0.value == value } ?? 0
    }
}

#Preview("Labelled numbers") {
    if let parameter = CustomizerPreviewData.parameter("size"), case .dropdown(let options) = parameter.control {
        CustomizerDropdown(options: options, value: parameter.initial, change: { _ in })
            .padding()
            .frame(width: 200)
    }
}

#Preview("Strings") {
    if let parameter = CustomizerPreviewData.parameter("finish"), case .dropdown(let options) = parameter.control {
        CustomizerDropdown(options: options, value: parameter.initial)
            .padding()
            .frame(width: 200)
    }
}
