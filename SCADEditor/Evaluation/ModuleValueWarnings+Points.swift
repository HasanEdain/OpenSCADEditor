import Foundation

/// `polygon`'s and `polyhedron`'s points, and the paths or faces that index
/// them. Points that aren't a vector stop the check there; otherwise each
/// point that won't convert is warned of, then each path or face, each
/// index out of bounds counted against every point given, converted or not.
nonisolated extension ModuleValueWarnings {

    /// `polygon`: points of exactly two finite numbers; `paths` may be left out.
    static func polygon(points: Value, paths: Value) -> [String] {
        guard case .vector(let elements) = points else { return [pointsMessage(points)] }
        let pointWarnings = elements.enumerated().compactMap { index, point in
            VectorConversion.numbers(point, count: 2)?.allSatisfy(\.isFinite) == true ? nil
                : "Unable to convert points[\(index)] = \(point.echoed) to a vec2 of numbers"
        }
        if case .undef = paths { return pointWarnings }
        return pointWarnings + indices(paths, named: "paths", pointCount: elements.count)
    }

    /// `polyhedron`: points read as `translate` reads its vector; `faces`
    /// are required.
    static func polyhedron(points: Value, faces: Value) -> [String] {
        guard case .vector(let elements) = points else { return [pointsMessage(points)] }
        let pointWarnings = elements.enumerated().compactMap { index, point in
            VectorConversion.finiteVec3(point) ? nil
                : "Unable to convert points[\(index)] = \(point.echoed) to a vec3 of numbers"
        }
        return pointWarnings + indices(faces, named: "faces", pointCount: elements.count)
    }

    private static func pointsMessage(_ points: Value) -> String {
        "Unable to convert points = \(points.echoed) to a vector of coordinates"
    }

    /// Each path's or face's indices: a vector of vectors of numbers, each
    /// index below `pointCount`.
    private static func indices(_ lists: Value, named name: String, pointCount: Int) -> [String] {
        guard case .vector(let lists) = lists else {
            return ["Unable to convert \(name) = \(lists.echoed) to a vector of vector of point indices"]
        }
        var warnings: [String] = []
        for (i, list) in lists.enumerated() {
            guard case .vector(let entries) = list else {
                warnings.append("Unable to convert \(name)[\(i)] = \(list.echoed) to a vector of numbers")
                continue
            }
            for (j, entry) in entries.enumerated() {
                guard let number = entry.number else {
                    warnings.append("Unable to convert \(name)[\(i)][\(j)] = \(entry.echoed) to a number")
                    continue
                }
                let index = pointIndex(number)
                if index >= UInt64(pointCount) {
                    warnings.append("Point index \(index) is out of bounds (from \(name)[\(i)][\(j)])")
                }
            }
        }
        return warnings
    }

    /// An index as OpenSCAD 2026.10.31 converts it to `size_t` on Apple
    /// silicon: truncated, a negative number or `nan` 0, one past the
    /// largest saturating to it (`inf` is 18446744073709551615).
    static func pointIndex(_ number: Double) -> UInt64 {
        guard number > 0 else { return 0 }
        guard number < 0x1p64 else { return .max }
        return UInt64(number)
    }
}
