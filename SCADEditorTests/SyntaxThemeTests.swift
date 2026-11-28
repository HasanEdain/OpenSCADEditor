import AppKit
import Testing
@testable import SCADEditor

/// The standard palette is readable in light and dark mode, and what color
/// alone can't tell apart has a second cue.
@MainActor
@Suite("Syntax theme — readable colors, and a cue besides color")
struct SyntaxThemeTests {

    @Test(arguments: ColorSlot.allCases)
    func everyColorIsNamedInTheCatalog(_ slot: ColorSlot) {
        #expect(NSColor(named: slot.assetName) != nil)
    }

    @Test(arguments: HighlightStyle.allCases)
    func everyStyleHasItsOwnSlot(_ style: HighlightStyle) {
        #expect(!ColorSlot(style).isBackground)
        #expect(SyntaxTheme.standard.color(for: style) == NSColor(named: ColorSlot(style).assetName))
    }

    /// Text colors against the editor's background; the bracket pair's
    /// background under plain text.
    @Test(arguments: ColorSlot.allCases)
    func everyStandardColorIsReadable(_ slot: ColorSlot) throws {
        for appearance in ThemeAppearance.allCases {
            let ratio = try #require(SyntaxTheme.standard.contrast(for: slot, in: appearance))
            #expect(ratio >= SyntaxTheme.minimumContrast, "\(slot) in \(appearance): \(ratio)")
        }
    }

    /// An error token and a string are both red: the error alone is
    /// underlined, and nothing else is, so it can't be taken for a string.
    @Test func whatRedOrGreenCouldConfuseHasAnotherCue() {
        let underlined = HighlightStyle.allCases.filter(SyntaxTheme.isUnderlined)
        #expect(underlined == [.error])
    }

    /// No style changes the font, so no line changes height and no glyph width.
    @Test(arguments: HighlightStyle.allCases)
    func everyStyleKeepsTheEditorsFont(_ style: HighlightStyle) {
        let font = EditorStyle.standard.font
        #expect(SyntaxTheme.standard.attributes(for: style, font: font, textColor: .textColor)[.font] as? NSFont == font)
    }

    @Test func plainTextHasTheEditorsFontAndColor() {
        let font = EditorStyle.standard.font
        let plain = SyntaxTheme.standard.attributes(for: nil, font: font, textColor: .textColor)
        #expect(plain[.font] as? NSFont == font)
        #expect(plain[.underlineStyle] == nil)
        let error = SyntaxTheme.standard.attributes(for: .error, font: font, textColor: .textColor)
        #expect(error[.underlineStyle] as? Int == NSUnderlineStyle.single.union(.patternDot).rawValue)
    }

    // MARK: Contrast

    @Test func contrastRunsFromOneToTwentyOne() throws {
        let black = try #require(SRGBColor(red: 0, green: 0, blue: 0))
        let white = try #require(SRGBColor(red: 1, green: 1, blue: 1))
        #expect(abs(black.contrast(with: white) - 21) < 0.001)
        #expect(white.contrast(with: black) == black.contrast(with: white))
        #expect(white.contrast(with: white) == 1)
    }
}
