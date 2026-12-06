import Foundation
import Testing
@testable import SCADEditor

/// What the customizer panel shows: the parameters gathered into a section
/// per group, in the file's order, and the last good reading kept while a
/// statement is being typed.
@Suite("Customizer panel — sections and the reading it shows")
struct CustomizerPanelTests {

    private func read(_ text: String) -> [CustomizerParameter] {
        CustomizerReader.parameters(in: Parser.parse(SourceText(text)))
    }

    @Test func parametersGatherUnderTheirGroupWhereItFirstAppears() {
        let groups = CustomizerGroup.grouped(read("/* [A] */\na = 1;\n/* [B] */\nb = 2;\n/* [A] */\nc = 3;\n"))
        #expect(groups.map(\.name) == ["A", "B"])
        #expect(groups.map { $0.parameters.map(\.name) } == [["a", "c"], ["b"]])
    }

    @Test func noGroupIsASectionWithoutAHeader() {
        let groups = CustomizerGroup.grouped(read("a = 1;\n/* note */\nb = 2;\n"))
        #expect(groups.map(\.name) == ["Parameters", nil])
        #expect(groups.map(\.id) == [0, 1])
    }

    @Test func noParametersIsNoSection() {
        #expect(CustomizerGroup.grouped([]).isEmpty)
    }

    @Test func aStatementBeingTypedKeepsTheLastGoodReading() {
        let good = read("width = 10; // [0:50]\n")
        let typing = Parser.parse(SourceText("width = 10; // [0:50]\nheight = \n"))
        #expect(CustomizerReader.parameters(in: typing, keeping: good) == good)
        let fixed = Parser.parse(SourceText("width = 10; // [0:50]\nheight = 4;\n"))
        #expect(CustomizerReader.parameters(in: fixed, keeping: good).map(\.name) == ["width", "height"])
    }

    /// The previews read real text: every kind of control is there.
    @Test func thePreviewDataHoldsEveryControl() {
        let kinds = Set(CustomizerPreviewData.parameters.map { parameter -> String in
            switch parameter.control {
            case .slider: "slider"
            case .spinbox: "spinbox"
            case .dropdown: "dropdown"
            case .checkbox: "checkbox"
            case .text: "text"
            case .vector(let slider): slider == nil ? "fields" : "sliders"
            }
        })
        #expect(kinds == ["slider", "spinbox", "dropdown", "checkbox", "text", "fields", "sliders"])
    }
}
