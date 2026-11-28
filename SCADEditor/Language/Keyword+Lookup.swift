import Foundation

/// Keywords found from a name's bytes, for the lexer.
nonisolated extension Keyword {

    private static let spellings: [(bytes: [UInt8], keyword: Keyword)] = allCases.map { (Array($0.rawValue.utf8), $0) }
    /// No keyword is longer, so a longer name is never compared.
    private static let longest = spellings.map(\.bytes.count).max() ?? 0

    /// The keyword `name` spells, or `nil`, without making a string.
    static func matching(_ name: ArraySlice<UInt8>) -> Keyword? {
        guard name.count <= longest else { return nil }
        return spellings.first { $0.bytes.count == name.count && $0.bytes.elementsEqual(name) }?.keyword
    }
}
