import Foundation
import os

/// What reading a parameter-set file came to: its sets, or why there are
/// none to show, a file the sandbox won't let the app read naming the
/// folder whose grant would cover it, as a `use` or a render's file does.
nonisolated enum ParameterSetReading: Equatable, Sendable {
    case read(ParameterSetFile)
    case missing(URL)
    case needsAccess(UnreadFile)
    /// The file could be opened but not read, with the system's reason.
    case failed(file: URL, reason: String)
    case refused(file: URL, ParameterSetFileError)

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "batch")

    /// Reads the set file at `file`, for the model `document` (when saved),
    /// whose folder and the file's share the folder a grant is asked for.
    static func read(_ file: URL, for document: URL?,
                     status: (URL) -> FileStatus = FileStatus.of,
                     contents: (URL) throws -> Data = { try Data(contentsOf: $0) }) -> ParameterSetReading {
        switch status(file) {
        case .missing:
            return .missing(file)
        case .needsAccess:
            let folder = document.map { LibraryResolver.commonFolder($0.deletingLastPathComponent(), file) }
                ?? file.deletingLastPathComponent()
            return .needsAccess(UnreadFile(file: file, folder: folder))
        case .readable:
            let data: Data
            do {
                data = try contents(file)
            } catch {
                logger.error("a set file couldn't be read: \(error.localizedDescription, privacy: .public)")
                return .failed(file: file, reason: error.localizedDescription)
            }
            do {
                return .read(try ParameterSetFile(data: data))
            } catch {
                logger.notice("a set file was refused: \(error.message, privacy: .public)")
                return .refused(file: file, error)
            }
        }
    }
}
