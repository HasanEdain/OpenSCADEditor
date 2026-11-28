import Foundation

/// A `use` or `include` in the document that the app may not read yet: where
/// its file name is, the file, and the folder whose grant covers it.
struct AccessNeed: Equatable {
    /// The UTF-16 offset of the `<…>` in the text analysed.
    let location: Int
    let name: String
    let file: URL
    let folder: URL

    /// What the marker says.
    var message: String {
        "Can't read \(name) without access to “\(folder.lastPathComponent)”"
    }
}
