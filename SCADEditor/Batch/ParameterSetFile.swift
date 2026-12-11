import Foundation

/// A parameter-set file, the kind OpenSCAD's customizer saves beside a model
/// (`box.json` for `box.scad`): `{"parameterSets": {"<set>": {…}, …}}`.
/// It keeps the bytes it was read from, so a batch passes OpenSCAD exactly
/// the file whose sets it listed, and the names in the file's order,
/// repeats kept, as `Tools/scad-batch` lists them.
nonisolated struct ParameterSetFile: Equatable, Sendable {

    private static let setsKey = "parameterSets"
    private static let setFileExtension = "json"

    /// The file as read.
    let data: Data
    /// Every set's name, in the file's order, a repeated name as often as it appears.
    let setNames: [String]

    /// The set file OpenSCAD's customizer keeps for `model`: its name with
    /// `.json` for its extension, beside it.
    static func besideModel(_ model: URL) -> URL {
        model.deletingPathExtension().appendingPathExtension(setFileExtension)
    }

    /// Reads `data` as OpenSCAD's `-p` would, refusing what it couldn't
    /// render faithfully: JSON it can't read, a file without a
    /// `parameterSets` object whose every set is an object, or one holding
    /// `parameterSets` twice.
    init(data: Data) throws(ParameterSetFileError) {
        let root: JSONNode
        do {
            root = try JSONValueReader.node(of: data, reading: .parameterSetFile)
        } catch {
            throw .notJSON(error.reason)
        }
        guard case .object(let members) = root else { throw .notSetFile }
        let sets = members.filter { $0.name.utf8.elementsEqual(Self.setsKey.utf8) }
        guard sets.count <= 1 else { throw .repeatedParameterSets }
        guard case .object(let named)? = sets.first?.value else { throw .notSetFile }
        for set in named {
            guard case .object = set.value else { throw .notSetFile }
        }
        self.data = data
        setNames = named.map(\.name)
    }
}
