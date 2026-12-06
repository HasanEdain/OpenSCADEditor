import SwiftUI

/// A string's field, kept to its maximum length when it has one. What is
/// typed is written on Return or leaving the field, one action, never a
/// keystroke at a time.
struct CustomizerTextField: View {

    let value: String
    let maxLength: Int?
    /// Called with the text entered; `nil` while it can't change the file.
    var change: ((String) -> Void)?
    @State private var draft: String?
    @FocusState private var focused: Bool

    var body: some View {
        TextField("Text", text: SwiftUI.Binding(get: { draft ?? value }, set: { text in
            draft = maxLength.map { String(text.prefix($0)) } ?? text
        }))
        .textFieldStyle(.roundedBorder)
        .labelsHidden()
        .focused($focused)
        .onSubmit(commit)
        .onChange(of: focused) { _, isFocused in
            if !isFocused { commit() }
        }
        .disabled(change == nil)
    }

    private func commit() {
        guard let draft else { return }
        self.draft = nil
        if draft != value { change?(draft) }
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
