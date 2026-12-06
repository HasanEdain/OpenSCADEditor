import Foundation
import Testing
@testable import SCADEditor

/// What setting a parameter writes: only its value's text, where the file
/// assigns it last; in a vector only the numbers that changed; numbers in
/// their shortest form, strings quoted and escaped.
@Suite("Customizer edit — what a control writes into the file")
struct CustomizerEditTests {

    private func set(_ name: String, to value: CustomizerParameter.Value, in text: String) -> String? {
        guard let replacements = CustomizerEdit.replacements(setting: name, to: value, in: text) else { return nil }
        let result = NSMutableString(string: text)
        for replacement in replacements.sorted(by: { $0.range.location > $1.range.location }) {
            result.replaceCharacters(in: replacement.range, with: replacement.text)
        }
        return result as String
    }

    @Test func onlyTheValueChangesItsCommentAndSpacingStay() {
        #expect(set("width", to: .number(15), in: "width  =  10; // [0:5:50]\n") == "width  =  15; // [0:5:50]\n")
    }

    @Test(arguments: [(40.0, "40"), (12.5, "12.5"), (-3, "-3"), (0.125, "0.125"), (1e20, "1e+20")])
    func numbersAreWrittenShortest(_ number: Double, _ text: String) {
        #expect(CustomizerValueText.text(of: number) == text)
    }

    @Test func aSteppedValueIsRoundedToTheStepsDecimals() {
        #expect(CustomizerValueText.rounded(0.1 + 0.1 + 0.1, toStep: 0.1) == 0.3)
        #expect(CustomizerValueText.rounded(2.2500000001, toStep: 0.25) == 2.25)
        #expect(CustomizerValueText.rounded(7.4, toStep: 1) == 7)
    }

    @Test func stringsAndBooleansAreWrittenAsOpenSCADReadsThem() {
        #expect(set("label", to: .string("say \"hi\"\\ok"), in: "label = \"lid\";") == "label = \"say \\\"hi\\\"\\\\ok\";")
        #expect(set("rounded", to: .boolean(false), in: "rounded = true;") == "rounded = false;")
    }

    @Test func aVectorRewritesOnlyTheNumbersThatChanged() {
        #expect(set("offset", to: .vector([1, 9]), in: "offset = [1,2];") == "offset = [1,9];")
        #expect(set("offset", to: .vector([3, 4, 5]), in: "offset = [1,2];") == "offset = [3, 4, 5];")
    }

    @Test func theLastAssignmentIsTheOneWritten() {
        #expect(set("x", to: .number(7), in: "x = 1;\nx = 2;\n") == "x = 1;\nx = 7;\n")
    }

    @Test func aValueAlreadyHeldWritesNothingAndAMissingParameterIsNil() {
        #expect(CustomizerEdit.replacements(setting: "x", to: .number(1), in: "x = 1;") == [])
        #expect(CustomizerEdit.replacements(setting: "y", to: .number(1), in: "x = 1;") == nil)
    }

    /// Another line half typed doesn't stop a control writing.
    @Test func aSyntaxErrorElsewhereDoesntStopTheEdit() {
        #expect(set("x", to: .number(2), in: "x = 1;\ny = \n") == "x = 2;\ny = \n")
    }

    @Test func rangesCountUTF16() {
        #expect(set("w", to: .number(5), in: "// größer 😀\nw = 1;") == "// größer 😀\nw = 5;")
    }
}
