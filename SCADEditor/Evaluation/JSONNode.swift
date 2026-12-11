import Foundation

/// A JSON value as written: an object's members in the file's order, a
/// repeated key kept as often as it appears. What each reader of JSON makes
/// of that is its own: `import()` sorts and merges keys as OpenSCAD does
/// (`value`), a parameter-set file lists its sets in order, repeats included.
nonisolated indirect enum JSONNode: Equatable, Sendable {
    case object([Member])
    case array([JSONNode])
    case string(String)
    case number(Double)
    case bool(Bool)
    case null

    struct Member: Equatable, Sendable {
        let name: String
        let value: JSONNode
    }

    /// A step of `value`'s walk: a node to convert, or a container to build
    /// from the values its children left.
    private enum Step {
        case convert(JSONNode)
        case array(count: Int)
        case object(names: [String])
    }

    /// The OpenSCAD value `import()` reads it as, in OpenSCAD 2026.10.31: an
    /// object's keys in byte order, a repeated key taking its last value;
    /// `null` is `undef`. Walked with a stack of its own, not by recursion,
    /// so the deepest nesting the reader allows can't exhaust a small
    /// thread's stack.
    var value: Value {
        var steps: [Step] = [.convert(self)]
        var made: [Value] = []
        while let step = steps.popLast() {
            switch step {
            case .convert(.array(let elements)):
                steps.append(.array(count: elements.count))
                steps.append(contentsOf: elements.reversed().map(Step.convert))
            case .convert(.object(let members)):
                steps.append(.object(names: members.map(\.name)))
                steps.append(contentsOf: members.reversed().map { Step.convert($0.value) })
            case .convert(.string(let text)): made.append(.string(text))
            case .convert(.number(let number)): made.append(.number(number))
            case .convert(.bool(let truth)): made.append(.bool(truth))
            case .convert(.null): made.append(.undef)
            case .array(let count):
                let elements = Array(made.suffix(count))
                made.removeLast(count)
                made.append(.vector(elements))
            case .object(let names):
                let values = made.suffix(names.count)
                made.removeLast(names.count)
                var byKey: [[UInt8]: (name: String, value: Value)] = [:]
                for (name, value) in zip(names, values) { byKey[Array(name.utf8)] = (name, value) }
                made.append(.object(ObjectValue(byKey.sorted { $0.key.lexicographicallyPrecedes($1.key) }.map(\.value))))
            }
        }
        // The walk leaves exactly the root's value.
        return made.last ?? .undef
    }
}
