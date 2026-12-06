import Foundation

/// A run of parameters under one group name, as the panel shows them: a
/// section per group in the order the file first names it, a parameter in
/// no group (after a plain block comment) in a section of its own with no
/// header.
nonisolated struct CustomizerGroup: Equatable, Sendable, Identifiable {

    let name: String?
    let parameters: [CustomizerParameter]
    /// Its place among the groups: two runs of no group stay apart.
    let index: Int

    var id: Int { index }

    /// `parameters` gathered by group, each group where it first appears.
    static func grouped(_ parameters: [CustomizerParameter]) -> [CustomizerGroup] {
        var order: [String?] = []
        var members: [String?: [CustomizerParameter]] = [:]
        for parameter in parameters {
            if members[parameter.group] == nil { order.append(parameter.group) }
            members[parameter.group, default: []].append(parameter)
        }
        return order.enumerated().map { index, name in
            CustomizerGroup(name: name, parameters: members[name] ?? [], index: index)
        }
    }
}
