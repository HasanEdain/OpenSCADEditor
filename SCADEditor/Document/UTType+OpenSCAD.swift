import UniformTypeIdentifiers

extension UTType {
    /// An OpenSCAD `.scad` file. Imported, not exported: OpenSCAD's format,
    /// whose own app declares no type for it (the system knows `.scad` only
    /// as a dynamic type), so the app declares it in its Info.plist,
    /// conforming to plain text and source code.
    static var openSCADSource: UTType { UTType(importedAs: "org.openscad.scad") }
}
