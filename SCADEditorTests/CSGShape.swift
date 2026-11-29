import Foundation
@testable import SCADEditor

/// OpenSCAD's flattened CSG (`.csg`) as a tree, with what calling a module
/// adds and doesn't change taken out: a `group()` of one child is that
/// child, and a group's children join its parent's where the parent unions
/// them, so an extract's new call compares equal to the code it replaced.
/// Under `difference`, `intersection` and `minkowski` a group of several
/// stays, since there it is one child (`ExtractPlan.separatingModules`).
struct CSGShape: Equatable, CustomStringConvertible {

    /// A node's own line, without its `{` or `;`: `cylinder($fn = 0, …)`.
    let header: String
    let children: [CSGShape]

    /// The top level of `text`, as children of an implicit union.
    static func parse(_ text: String) -> CSGShape {
        var stack: [(header: String, children: [CSGShape])] = [("", [])]
        for line in text.split(separator: "\n").map({ $0.trimmingCharacters(in: .whitespaces) }) where !line.isEmpty {
            if line == "}" {
                guard stack.count > 1, let done = stack.popLast() else { continue }
                stack[stack.count - 1].children.append(CSGShape(header: done.header, children: done.children))
            } else if line.hasSuffix("{") {
                stack.append((String(line.dropLast()).trimmingCharacters(in: .whitespaces), []))
            } else {
                stack[stack.count - 1].children.append(CSGShape(header: String(line.dropLast(line.hasSuffix(";") ? 1 : 0)), children: []))
            }
        }
        return CSGShape(header: "", children: stack.first?.children ?? [])
    }

    private static let group = "group()"

    /// The tree with module calls' groups taken out where they change nothing.
    var normalized: CSGShape {
        let separates = ExtractPlan.separatingModules.contains { header.hasPrefix($0 + "(") }
        let children = children.map(\.normalized).flatMap { child -> [CSGShape] in
            if child.header == Self.group, child.children.count == 1 { return child.children }
            if child.header == Self.group, !separates { return child.children }
            return [child]
        }
        return CSGShape(header: header, children: children)
    }

    var description: String { lines(indent: "").joined(separator: "\n") }

    private func lines(indent: String) -> [String] {
        guard !header.isEmpty else { return children.flatMap { $0.lines(indent: indent) } }
        if children.isEmpty { return [indent + header + ";"] }
        return [indent + header + " {"] + children.flatMap { $0.lines(indent: indent + "\t") } + [indent + "}"]
    }
}
