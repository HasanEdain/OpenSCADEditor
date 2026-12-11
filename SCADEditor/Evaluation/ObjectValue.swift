import Foundation

/// An OpenSCAD object: named members in order, as 2026.10.31 has them
/// (checked by running it). `object()` keeps the order its names are
/// written in; `import()` of JSON gives its keys in byte order. A name
/// given twice keeps its first place and takes its last value.
nonisolated struct ObjectValue: Equatable {

    struct Member: Equatable {
        let name: String
        let value: Value
    }

    let members: [Member]

    /// The object of `pairs`, in their order, a repeated name merged.
    init(_ pairs: [(name: String, value: Value)]) {
        var members: [Member] = []
        var places: [String: Int] = [:]
        for (name, value) in pairs {
            if let place = places[name] {
                members[place] = Member(name: name, value: value)
            } else {
                places[name] = members.count
                members.append(Member(name: name, value: value))
            }
        }
        self.members = members
    }

    static let empty = ObjectValue([])

    /// Builds an object member by member, as `object()` does: setting a
    /// name it has keeps its place, removing one forgets its place, so set
    /// again it comes last.
    struct Builder {
        private var names: [String] = []
        private var values: [String: Value] = [:]

        mutating func set(_ name: String, _ value: Value) {
            if values.updateValue(value, forKey: name) == nil { names.append(name) }
        }

        mutating func set(_ object: ObjectValue) {
            for member in object.members { set(member.name, member.value) }
        }

        mutating func remove(_ name: String) {
            guard values.removeValue(forKey: name) != nil else { return }
            names.removeAll { $0 == name }
        }

        var object: ObjectValue {
            ObjectValue(names.compactMap { name in values[name].map { (name, $0) } })
        }
    }

    var isEmpty: Bool { members.isEmpty }
    var count: Int { members.count }
    var names: [String] { members.map(\.name) }

    /// The value named `name`; `nil` when it has none.
    subscript(name: String) -> Value? {
        members.first { $0.name == name }?.value
    }

    /// `==`: the same names in the same order, their values equal.
    func equals(_ other: ObjectValue) -> Bool {
        count == other.count && zip(members, other.members).allSatisfy {
            $0.name == $1.name && $0.value.equals($1.value)
        }
    }

    /// As `echo` writes it: `{ a = 1; b = "x"; }`, and `{ }` when empty.
    var echoed: String {
        "{ " + members.map { "\($0.name) = \($0.value.echoed); " }.joined() + "}"
    }
}
