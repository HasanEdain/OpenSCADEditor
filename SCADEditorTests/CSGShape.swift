import Foundation
@testable import SCADEditor

/// OpenSCAD's flattened CSG (`.csg`) as a tree, with what calling a module
/// adds and doesn't change taken out (`union()` read as the `group()` it
/// equals): a `group()` of one child is that
/// child, and a group's children join its parent's where the parent unions
/// them, so an extract's new call compares equal to the code it replaced.
/// Under `difference`, `intersection` and `minkowski` a group of several
/// stays, since there it is one child (`ChildGrouping.separatingModules`),
/// but for one among a difference's later children, which it unions.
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
    private static let difference = "difference("
    private static let union = "union()"

    /// The tree with module calls' groups taken out where they change nothing.
    var normalized: CSGShape { normalized(topLevelApart: false) }

    /// The tree normalized; with `topLevelApart` (`lazy-union`), the top
    /// level keeps its children apart, each an object of its own.
    func normalized(topLevelApart: Bool) -> CSGShape {
        let separates = ChildGrouping.separatingModules.contains { header.hasPrefix($0 + "(") }
            || (topLevelApart && header.isEmpty)
        let isDifference = header.hasPrefix(Self.difference)
        let children = children.map(\.normalized).map { child in
            // `union()` unions its children as a module call's `group()` does.
            child.header == Self.union ? CSGShape(header: Self.group, children: child.children) : child
        }.enumerated().flatMap { index, child -> [CSGShape] in
            if child.header == Self.group, child.children.count == 1 { return child.children }
            if child.header == Self.group, !separates { return child.children }
            // A − (B ∪ C) is A − B − C: a group among a difference's later children changes nothing.
            if child.header == Self.group, isDifference, index > 0 { return child.children }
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
