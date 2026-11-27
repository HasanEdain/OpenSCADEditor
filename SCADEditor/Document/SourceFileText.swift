import Foundation
import os

/// A `.scad` file's bytes as text and back, exactly: UTF-8, as OpenSCAD reads
/// it, with line endings and a byte-order mark kept as they are, so saving
/// an unchanged file writes the same bytes.
nonisolated enum SourceFileText {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "document")

    /// The file's text; an encoding error when it isn't UTF-8, rather than
    /// text read some other way and saved back changed.
    static func text(from data: Data) throws -> String {
        // Swift's validating decode, not Foundation's, which drops a
        // byte-order mark and so would save the file changed.
        guard let text = String(validating: data, as: UTF8.self) else {
            logger.error("a document isn't UTF-8 (\(data.count, privacy: .public) bytes)")
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        return text
    }

    static func data(from text: String) -> Data {
        Data(text.utf8)
    }
}
