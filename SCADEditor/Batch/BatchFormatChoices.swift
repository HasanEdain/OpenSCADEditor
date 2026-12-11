import SwiftUI

/// A checkbox for each format Export Variants… offers.
struct BatchFormatChoices: View {

    @SwiftUI.Binding var formats: Set<BatchFormat>

    var body: some View {
        VStack(alignment: .leading) {
            Text("Formats").font(.headline)
            HStack {
                ForEach(BatchExportChoices.offeredFormats, id: \.self) { format in
                    Toggle(format.title, isOn: binding(for: format))
                        .toggleStyle(.checkbox)
                }
            }
        }
    }

    private func binding(for format: BatchFormat) -> SwiftUI.Binding<Bool> {
        SwiftUI.Binding(get: { formats.contains(format) },
                set: { isOn in
                    if isOn { formats.insert(format) } else { formats.remove(format) }
                })
    }
}

#Preview("Default") {
    @Previewable @State var formats = BatchExportChoices.defaultFormats
    BatchFormatChoices(formats: $formats).padding()
}

#Preview("None") {
    @Previewable @State var formats: Set<BatchFormat> = []
    BatchFormatChoices(formats: $formats).padding()
}
