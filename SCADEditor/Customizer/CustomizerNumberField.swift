import SwiftUI

/// A number field with a stepper moving it by `step`: OpenSCAD's spinbox.
/// A typed number is written as typed, on Return or leaving the field; a
/// step is rounded to the step's decimals. Each is one action.
struct CustomizerNumberField: View {

    let value: Double
    let step: Double
    /// Called with each value it is given; `nil` while it can't change the file.
    var change: ((Double) -> Void)?

    var body: some View {
        HStack {
            TextField("Value", value: SwiftUI.Binding(get: { value }, set: { change?($0) }), format: .number)
                .multilineTextAlignment(.trailing)
                .textFieldStyle(.roundedBorder)
                .labelsHidden()
            Stepper("Value", value: SwiftUI.Binding(get: { value }, set: { change?(CustomizerValueText.rounded($0, toStep: step)) }),
                    step: step)
                .labelsHidden()
        }
        .disabled(change == nil)
    }
}

#Preview("Half steps") {
    CustomizerNumberField(value: 12.5, step: 0.5, change: { _ in })
        .padding()
        .frame(width: 200)
}

#Preview("Read only") {
    CustomizerNumberField(value: 3, step: 1)
        .padding()
        .frame(width: 200)
}
