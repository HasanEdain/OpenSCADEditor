import Foundation

/// A format a batch writes each set in: `Tools/scad-batch`'s `--format`
/// names, one for one, so the two can be compared on the same formats.
nonisolated enum BatchFormat: String, CaseIterable, Sendable {
    /// STL, written binary: the batch's default (`ENGINEERING_LOCAL.md`).
    case stl
    case asciiSTL = "asciistl"
    case binarySTL = "binstl"
    case threeMF = "3mf"
    case off, obj, wrl, pov, svg, dxf, pdf, png, csg

    /// The file extension it writes, without its dot.
    var fileExtension: String {
        switch self {
        case .stl, .asciiSTL, .binarySTL: "stl"
        default: rawValue
        }
    }

    /// What the Export Variants… sheet calls it.
    var title: String {
        switch self {
        case .stl: "STL (binary)"
        case .asciiSTL: "ASCII STL"
        case .binarySTL: "Binary STL"
        case .threeMF: "3MF"
        default: rawValue.uppercased()
        }
    }

    /// OpenSCAD's `--export-format` for it: plain STL means binary here,
    /// where OpenSCAD's own `stl` is ASCII (`Spikes/BatchCLI.md`).
    var exportFormat: String {
        self == .stl ? BatchFormat.binarySTL.rawValue : rawValue
    }
}
