import Foundation

/// The experimental features OpenSCAD's own Preferences › Features turn on,
/// read from its preferences file: a property list whose `feature.<name>`
/// keys hold a Boolean. The command line ignores that file, so renders pass
/// each name as `--enable=<name>` (`features-render`).
nonisolated struct OpenSCADFeatures: Equatable, Sendable {

    /// What every feature's key starts with.
    static let keyPrefix = "feature."

    /// The names turned on, sorted, so arguments and messages are stable.
    let enabled: [String]
    /// `feature.` keys whose value isn't a Boolean, left off and reported.
    let unreadable: [String]

    /// Why a preferences file couldn't be read as one.
    enum ReadError: Error, Equatable {
        /// Not a property list at all.
        case notPropertyList
        /// A property list, but not a dictionary of settings.
        case notDictionary
    }

    /// What OpenSCAD 2026.10.31 prints for a built-in whose experimental
    /// feature isn't enabled: `Experimental builtin function 'import' is not
    /// enabled`, or `module 'roof'`. (`vector-swizzle` prints nothing.)
    private static let notEnabledPattern = /Experimental builtin (?:function|module) '([^']+)' is not enabled/

    /// The built-ins OpenSCAD's `output` says need a feature that wasn't
    /// enabled, each once, in the order first named.
    static func notEnabled(in output: String) -> [String] {
        var names: [String] = []
        for match in output.matches(of: notEnabledPattern) {
            let name = String(match.1)
            if !names.contains(name) { names.append(name) }
        }
        return names
    }

    init(enabled: [String], unreadable: [String] = []) {
        self.enabled = enabled.sorted()
        self.unreadable = unreadable.sorted()
    }

    /// Reads a preferences file's contents, binary or XML.
    init(propertyList data: Data) throws(ReadError) {
        let root: Any
        do {
            root = try PropertyListSerialization.propertyList(from: data, format: nil)
        } catch {
            throw .notPropertyList
        }
        guard let settings = root as? [String: Any] else { throw .notDictionary }
        var enabled: [String] = []
        var unreadable: [String] = []
        for (key, value) in settings where key.hasPrefix(Self.keyPrefix) {
            let name = String(key.dropFirst(Self.keyPrefix.count))
            guard !name.isEmpty else { continue }
            // A property-list Boolean arrives as an NSNumber; only a real
            // Boolean counts, so a stray number or string isn't read as on.
            guard let number = value as? NSNumber, CFGetTypeID(number) == CFBooleanGetTypeID() else {
                unreadable.append(name)
                continue
            }
            if number.boolValue { enabled.append(name) }
        }
        self.init(enabled: enabled, unreadable: unreadable)
    }
}
