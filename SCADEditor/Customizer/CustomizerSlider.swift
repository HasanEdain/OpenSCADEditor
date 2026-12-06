import SwiftUI

/// A slider offering only the values OpenSCAD reaches: from min, in whole
/// steps, up to max, each rounded to the step's decimals; the value beside
/// it. A drag reports each value and then its end, so the file takes it as
/// one undo step, and shows the dragged value while the file catches up; a
/// move from the keyboard is a whole action of its own. A slider OpenSCAD
/// widened to a single value shows the value alone.
struct CustomizerSlider: View {

    let slider: CustomizerParameter.Slider
    let value: Double
    /// Called with each value it moves to; `nil` while it can't change the file.
    var change: ((Double, CustomizerPhase) -> Void)?
    @State private var dragged: Double?
    @State private var isDragging = false

    var body: some View {
        HStack {
            if lower < upper {
                Slider(value: SwiftUI.Binding(get: { dragged ?? value }, set: move), in: lower ... upper, step: step,
                       onEditingChanged: dragChanged)
                    .disabled(change == nil)
            }
            Text(Value.number(dragged ?? value).echoed)
                .monospacedDigit()
                .frame(minWidth: Self.valueWidth, alignment: .trailing)
        }
    }

    private func move(to raw: Double) {
        let value = CustomizerValueText.rounded(raw, toStep: step)
        if isDragging {
            dragged = value
            change?(value, .dragging)
        } else {
            change?(value, .whole)
        }
    }

    private func dragChanged(_ editing: Bool) {
        isDragging = editing
        guard !editing else { return }
        if let dragged { change?(dragged, .dragEnded) }
        dragged = nil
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
        CustomizerSlider(slider: slider, value: value, change: { _, _ in })
            .padding()
            .frame(width: 260)
    }
}

#Preview("Widened to one value") {
    CustomizerSlider(slider: .init(min: 5, step: -1, max: 5), value: 5)
        .padding()
        .frame(width: 260)
}
