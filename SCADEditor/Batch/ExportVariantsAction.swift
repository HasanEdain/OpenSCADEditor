import Foundation

/// One window's Export Variants…, for the Model menu: opens its sheet.
struct ExportVariantsAction {

    static let title = "Export Variants…"

    let present: () -> Void

    func callAsFunction() {
        present()
    }
}
