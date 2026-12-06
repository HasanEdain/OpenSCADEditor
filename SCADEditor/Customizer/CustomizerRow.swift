import SwiftUI

/// One parameter: its caption (or name), its name beneath a caption, and
/// the control its reading gives it.
struct CustomizerRow: View {

    let parameter: CustomizerParameter
    /// Called with the value a control sets and the action's phase; `nil` while controls can't change the file.
    var change: ((CustomizerParameter.Value, CustomizerPhase) -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            Text(parameter.caption ?? parameter.name)
            if parameter.caption != nil {
                Text(parameter.name)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            control
        }
    }

    @ViewBuilder private var control: some View {
        switch (parameter.control, parameter.initial) {
        case (.slider(let slider), .number(let value)):
            CustomizerSlider(slider: slider, value: value, change: change.map { change in { change(.number($0), $1) } })
        case (.spinbox(let step), .number(let value)):
            CustomizerNumberField(value: value, step: step, change: change.map { change in { change(.number($0), .whole) } })
        case (.dropdown(let options), let value):
            CustomizerDropdown(options: options, value: value, change: change.map { change in { change($0, .whole) } })
        case (.checkbox, .boolean(let flag)):
            Toggle("On", isOn: SwiftUI.Binding(get: { flag }, set: { change?(.boolean($0), .whole) }))
                .labelsHidden()
                .disabled(change == nil)
        case (.text(let maxLength), .string(let text)):
            CustomizerTextField(value: text, maxLength: maxLength, change: change.map { change in { change(.string($0), .whole) } })
        case (.vector(let slider), .vector(let values)):
            CustomizerVectorFields(values: values, slider: slider, change: change.map { change in { change(.vector($0), $1) } })
        default:
            Text(CustomizerAnnotation.name(of: parameter.initial))
                .textSelection(.enabled)
        }
    }

    private static let spacing: CGFloat = 4
}

#Preview("Captioned slider") {
    if let parameter = CustomizerPreviewData.parameter("width") {
        CustomizerRow(parameter: parameter, change: { _, _ in })
            .padding()
            .frame(width: 280)
    }
}

#Preview("Checkbox, read only") {
    if let parameter = CustomizerPreviewData.parameter("rounded") {
        CustomizerRow(parameter: parameter)
            .padding()
            .frame(width: 280)
    }
}
