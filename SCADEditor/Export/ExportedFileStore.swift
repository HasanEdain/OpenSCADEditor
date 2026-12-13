import Foundation
import os

/// Each model's last export (`ExportedFile`), in the app's key-value
/// storage, keyed by the model's standardized path: a model moved or renamed
/// starts afresh, and its export is chosen again.
struct ExportedFileStore {

    /// The storage key; its suffix versions what is stored under it.
    static let key = "exportedFiles.v1"

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "export")

    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    /// The file `model` was last exported to, if any is remembered.
    func file(for model: URL) -> ExportedFile? {
        all()[Self.id(of: model)]
    }

    /// Remembers `file` as `model`'s export, replacing any before it.
    func remember(_ file: ExportedFile, for model: URL) {
        var files = all()
        files[Self.id(of: model)] = file
        save(files)
    }

    /// Forgets `model`'s export, so the next one asks where.
    func forget(_ model: URL) {
        var files = all()
        files[Self.id(of: model)] = nil
        save(files)
    }

    private static func id(of model: URL) -> String {
        model.standardizedFileURL.path
    }

    private func all() -> [String: ExportedFile] {
        guard let data = defaults.data(forKey: Self.key) else { return [:] }
        do {
            return try JSONDecoder().decode([String: ExportedFile].self, from: data)
        } catch {
            Self.logger.error("the remembered exports couldn't be read, so each asks where again: \(error.localizedDescription, privacy: .public)")
            return [:]
        }
    }

    private func save(_ files: [String: ExportedFile]) {
        do {
            defaults.set(try JSONEncoder().encode(files), forKey: Self.key)
        } catch {
            Self.logger.error("the remembered exports couldn't be saved: \(error.localizedDescription, privacy: .public)")
        }
    }
}
