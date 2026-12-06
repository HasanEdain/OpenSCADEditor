import SwiftUI

/// A vector's numbers, each in its own field, or each a slider when the
/// comment gives a range.
struct CustomizerVectorFields: View {

    let values: [Double]
    let slider: CustomizerParameter.Slider?
    /// Called with the whole vector after one number changes; `nil` while it can't change the file.
    var change: (([Double], CustomizerPhase) -> Void)?

    var body: some View {
        if let slider {
            VStack {
                ForEach(values.indices, id: \.self) { index in
                    CustomizerSlider(slider: slider, value: values[safe: index] ?? 0, change: change.map { change in
                        { change(replacing(index, with: $0), $1) }
                    })
                }
            }
        } else {
            HStack {
                ForEach(values.indices, id: \.self) { index in
                    TextField("Value", value: SwiftUI.Binding(get: { values[safe: index] ?? 0 },
                                                      set: { change?(replacing(index, with: $0), .whole) }), format: .number)
                        .multilineTextAlignment(.trailing)
                        .textFieldStyle(.roundedBorder)
                        .labelsHidden()
                }
            }
            .disabled(change == nil)
        }
    }

    private func replacing(_ index: Int, with value: Double) -> [Double] {
        values.indices.map { $0 == index ? value : values[safe: $0] ?? 0 }
    }
}

#Preview("Fields") {
    CustomizerVectorFields(values: [0, 5, 2.5], slider: nil, change: { _, _ in })
        .padding()
        .frame(width: 260)
}

#Preview("Sliders") {
    CustomizerVectorFields(values: [1, 2], slider: .init(min: 0, step: 1, max: 10), change: { _, _ in })
        .padding()
        .frame(width: 260)
}
