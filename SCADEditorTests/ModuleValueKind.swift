import Foundation
@testable import SCADEditor

/// The kinds of warning a built-in module gives about its argument values,
/// as `Spikes/BuiltinModuleValues.md` found them; one `module-values-*` leaf
/// builds each. A probe line's kinds come from the parameters and `$`
/// variables it sets, never from the words of a message, so a warning the
/// editor fails to give can't pass as a kind not yet built.
enum ModuleValueKind: CaseIterable, Hashable {
    /// `cube`'s and `square`'s size, `translate`, `mirror`, `scale`,
    /// `rotate`, and `import`'s `origin`.
    case vectors
    /// `polygon`'s and `polyhedron`'s points, paths and faces.
    case points
    /// `$fn`, `$fs` and `$fa`, read by the modules that make facets.
    case facets
    /// A radius beside a diameter, and `offset`'s `r` beside `delta`.
    case radius
    /// `text`, `sphere`'s `style`, `linear_extrude` and `rotate_extrude`.
    case typed
    /// `color`.
    case colour

    /// The kinds the editor gives as OpenSCAD does, so far: each leaf adds
    /// its own as it lands.
    static let landed: Set<ModuleValueKind> = [.vectors, .points, .facets, .radius, .typed]

    /// The kind of warning that `parameter`, given alone to `module`, is
    /// about, or `nil` for one OpenSCAD never warns of by its value.
    static func of(module: String, parameter: String) -> ModuleValueKind? {
        switch module {
        case "cube", "square": parameter == "size" ? .vectors : nil
        case "translate", "mirror", "scale", "rotate": .vectors
        case "import": parameter == "origin" ? .vectors : nil
        // Without valid points, every parameter warns about the points.
        case "polygon", "polyhedron": .points
        case "circle", "offset": parameter == "chamfer" ? nil : .radius
        case "cylinder": ["h", "center"].contains(parameter) ? nil : .radius
        case "sphere": parameter == "style" ? .typed : .radius
        case "text", "linear_extrude", "rotate_extrude": .typed
        case "color": .colour
        default: nil
        }
    }
}
