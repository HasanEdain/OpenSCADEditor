import Foundation
import Observation
import SwiftUI
import UniformTypeIdentifiers
import os

/// An open `.scad` file: its text, read and written whole as UTF-8
/// (`SourceFileText`). The text view edits it; every edit goes through the
/// text view and the document's undo manager (`SourceTextCoordinator`),
/// which is how SwiftUI knows to save.
@Observable
final class SCADDocument: Document {

    private nonisolated static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "document")

    static let readableContentTypes: [UTType] = [.openSCADSource]

    private(set) var text: String
    /// Counts the times the text was replaced from outside the editor (the
    /// file opened or reverted), so the editor shows the new text; typing
    /// doesn't change it.
    private(set) var revision = 0

    init(text: String = "") {
        self.text = text
    }

    /// The text the editor now holds, after an edit made in it.
    func edited(_ text: String) {
        self.text = text
    }

    nonisolated func reader(configuration: sending ReadConfiguration) -> sending FileWrapperDocumentReader<String> {
        FileWrapperDocumentReader(configuration) { fileWrapper in
            guard let data = fileWrapper.regularFileContents else {
                Self.logger.error("a document has no contents to read")
                throw CocoaError(.fileReadCorruptFile)
            }
            return try SourceFileText.text(from: data)
        }
    }

    func apply(snapshot: sending String, previous: sending String?) async throws {
        text = snapshot
        revision += 1
    }

    nonisolated func writer(configuration: sending WriteConfiguration) -> sending FileWrapperDocumentWriter<String> {
        FileWrapperDocumentWriter(configuration) { snapshot, _ in
            FileWrapper(regularFileWithContents: SourceFileText.data(from: snapshot))
        }
    }

    func snapshot(contentType: UTType) async throws -> sending String {
        text
    }
}
