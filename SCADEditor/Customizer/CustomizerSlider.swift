import SwiftUI

/// A slider offering only the values OpenSCAD reaches: from min, in whole
/// steps, up to max; the value beside it. A slider OpenSCAD widened to a
/// single value shows the value alone.
struct CustomizerSlider: View {

    let slider: CustomizerParameter.Slider
    let value: Double
    /// Called with each value it moves to; `nil` while it can't change the file.
    var change: ((Double) -> Void)?

    var body: some View {
        HStack {
            if lower < upper {
                Slider(value: SwiftUI.Binding(get: { value }, set: { change?($0) }), in: lower ... upper, step: step)
                    .disabled(change == nil)
            }
            Text(Value.number(value).echoed)
                .monospacedDigit()
                .frame(minWidth: Self.valueWidth, alignment: .trailing)
        }
    }

    /// OpenSCAD's widening can leave min past max, and a step negative.
    private var lower: Double { Swift.min(slider.min, slider.max) }
    private var upper: Double { Swift.max(slider.min, slider.max) }
    private var step: Double { slider.step == 0 ? upper - lower : abs(slider.step) }

    private static let valueWidth: CGFloat = 40
}

#Preview("Stepped by five") {
    if let parameter = CustomizerPreviewData.parameter("width"), case .slider(let slider) = parameter.control,
       case .number(let value) = parameter.initial {
        CustomizerSlider(slider: slider, value: value, change: { _ in })
            .padding()
            .frame(width: 260)
    }
}

#Preview("Widened to one value") {
    CustomizerSlider(slider: .init(min: 5, step: -1, max: 5), value: 5)
        .padding()
        .frame(width: 260)
}
