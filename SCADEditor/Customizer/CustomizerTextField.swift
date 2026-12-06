import SwiftUI

/// A string's field, kept to its maximum length when it has one.
struct CustomizerTextField: View {

    let value: String
    let maxLength: Int?
    /// Called with each text it is given; `nil` while it can't change the file.
    var change: ((String) -> Void)?

    var body: some View {
        TextField("Text", text: SwiftUI.Binding(get: { value }, set: { text in
            change?(maxLength.map { String(text.prefix($0)) } ?? text)
        }))
        .textFieldStyle(.roundedBorder)
        .labelsHidden()
        .disabled(change == nil)
    }
}

#Preview("At most eight") {
    CustomizerTextField(value: "lid", maxLength: 8, change: { _ in })
        .padding()
        .frame(width: 200)
}

#Preview("Read only") {
    CustomizerTextField(value: "größer", maxLength: nil)
        .padding()
        .frame(width: 200)
}
