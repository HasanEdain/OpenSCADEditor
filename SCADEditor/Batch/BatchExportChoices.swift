import Foundation

/// What Export Variants… is asked to write: which of a set file's sets, by
/// their place in it, and in which formats. Every set starts chosen, and
/// binary STL alone.
nonisolated struct BatchExportChoices: Equatable, Sendable {

    /// The formats the sheet offers, in its order.
    static let offeredFormats: [BatchFormat] = [.stl, .asciiSTL, .threeMF, .off, .obj, .wrl]
    static let defaultFormats: Set<BatchFormat> = [.stl]

    let setFile: ParameterSetFile
    /// The chosen sets, by index into `setFile.setNames`: a repeated name is
    /// a row of its own, as the file lists it.
    var chosenSets: Set<Int>
    var formats: Set<BatchFormat>

    init(setFile: ParameterSetFile) {
        self.setFile = setFile
        chosenSets = Set(setFile.setNames.indices)
        formats = Self.defaultFormats
    }

    /// The files these choices write, each chosen set's formats in turn, in
    /// the file's order; or why they can't run, as the batch naming rule
    /// says. A chosen set whose name the file repeats is refused even if
    /// only one of its rows is chosen: OpenSCAD and the editor would read
    /// different values for it.
    func files() throws(BatchNamingRefusal) -> [BatchFile] {
        let names = setFile.setNames
        guard !names.isEmpty else { throw .noSets }
        guard !chosenSets.isEmpty else { throw .noSetChosen }
        let chosen = Set(chosenSets.compactMap { names.indices.contains($0) ? Array(names[$0].utf8) : nil })
        // Every row of a chosen name, so the rule sees a repeat as the file holds it.
        let rows = names.filter { chosen.contains(Array($0.utf8)) }
        return try BatchNaming.files(for: rows, formats: Self.offeredFormats.filter(formats.contains))
    }
}
