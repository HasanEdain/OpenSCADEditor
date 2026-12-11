import Foundation

/// The batch naming rule (`ENGINEERING_LOCAL.md`): each set's file is named
/// after the set alone, and the whole batch is refused before anything
/// renders if any name is unsafe. `Tools/scad-batch` follows the same rule,
/// check for check in the same order, so both give the same files or the
/// same first refusal.
///
/// Names are compared by their bytes, never as Swift strings: `==` on two
/// strings holds for canonically equivalent ones (`é` composed and
/// decomposed), which are two sets to OpenSCAD and two names to the script.
nonisolated enum BatchNaming {

    /// The most bytes a file name takes on APFS.
    static let nameMaxBytes = 255
    /// What a `/`, `:` or control character becomes.
    private static let replacement: Unicode.Scalar = "-"
    private static let separators: Set<Unicode.Scalar> = ["/", ":"]
    private static let hiddenPrefix: Unicode.Scalar = "."
    private static let nul: Unicode.Scalar = "\u{0}"

    /// A set's name made into a file name, before its extension.
    static func stem(of name: String) -> String {
        var scalars = String.UnicodeScalarView()
        for scalar in name.unicodeScalars {
            let unsafe = separators.contains(scalar) || BatchNameText.isControl(scalar)
            scalars.append(unsafe ? replacement : scalar)
        }
        return String(scalars)
    }

    /// The file a set is written to in a format.
    static func fileName(of name: String, in format: BatchFormat) -> String {
        stem(of: name) + "." + format.fileExtension
    }

    /// The key two file names collide by on the default APFS volume, which
    /// decomposes a name and folds its case fully (`ß` is `ss`, `ǅ` is `ǆ`,
    /// U+F900 is U+8C48), measured on the volume itself. Lowercase, upper,
    /// lower gives the full folding (`ẞ` uppercases to itself); the script
    /// computes the same in JavaScript.
    static func collisionKey(of fileName: String) -> [UInt8] {
        let folded = fileName.decomposedStringWithCanonicalMapping.lowercased().uppercased().lowercased()
        return Array(folded.decomposedStringWithCanonicalMapping.utf8)
    }

    /// Every file a batch of `names` (in the set file's order, repeats kept)
    /// writes in `formats`, each set's formats in turn; or why it can't run.
    static func files(for names: [String], formats: [BatchFormat]) throws(BatchNamingRefusal) -> [BatchFile] {
        if names.contains(where: { $0.unicodeScalars.contains(nul) }) { throw .nulInName }
        guard !names.isEmpty else { throw .noSets }
        guard !formats.isEmpty else { throw .noFormats }
        try checkExtensions(of: formats)
        var seenSets: Set<[UInt8]> = []
        var seenFiles: [[UInt8]: String] = [:]
        var files: [BatchFile] = []
        for name in names {
            guard seenSets.insert(Array(name.utf8)).inserted else { throw .repeatedSet(name) }
            guard !name.unicodeScalars.isEmpty else { throw .emptyName }
            let stem = stem(of: name)
            guard stem.unicodeScalars.first != hiddenPrefix else { throw .hiddenFile(set: name) }
            for format in formats {
                let file = stem + "." + format.fileExtension
                let bytes = file.utf8.count
                guard bytes <= nameMaxBytes else { throw .tooLong(set: name, bytes: bytes) }
                let key = collisionKey(of: file)
                if let first = seenFiles[key] { throw .collision(first: first, second: name, file: file) }
                seenFiles[key] = name
                files.append(BatchFile(setName: name, format: format, fileName: file))
            }
        }
        return files
    }

    /// Refuses two formats writing one extension, the first pair found.
    private static func checkExtensions(of formats: [BatchFormat]) throws(BatchNamingRefusal) {
        var byExtension: [String: BatchFormat] = [:]
        for format in formats {
            if let first = byExtension[format.fileExtension] { throw .formatsShareExtension(first, format) }
            byExtension[format.fileExtension] = format
        }
    }
}
