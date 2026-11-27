#if DEBUG
import Foundation
import os

/// A spike's findings: lines shown in the window and appended to
/// `Application Support/Spike/<fileName>` in the app's container, so they
/// can be read after the run.
struct SpikeReport {

    /// The file the findings are appended to.
    let fileName: String

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "spike")

    private(set) var lines: [String] = []

    /// Where the report is written; `nil` if Application Support is unavailable.
    var fileURL: URL? {
        guard let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                                     in: .userDomainMask).first else { return nil }
        return support.appending(path: "Spike", directoryHint: .isDirectory)
            .appending(path: fileName, directoryHint: .notDirectory)
    }

    mutating func add(_ line: String) {
        lines.append(line)
        Self.logger.notice("\(line, privacy: .public)")
        append(line + "\n")
    }

    private func append(_ text: String) {
        guard let url = fileURL else {
            Self.logger.error("no Application Support folder; report not saved")
            return
        }
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
                try Data().write(to: url)
            }
            let handle = try FileHandle(forWritingTo: url)
            defer { try? handle.close() }
            try handle.seekToEnd()
            try handle.write(contentsOf: Data(text.utf8))
        } catch {
            Self.logger.error("report not saved: \(error.localizedDescription, privacy: .public)")
        }
    }
}
#endif
