import AppKit
import Testing
@testable import SCADEditor

/// The colors chosen in Settings: saved as versioned JSON, read back
/// exactly, refused when unreadable, and used for their own appearance only.
@MainActor
@Suite("Theme overrides — chosen colors, saved and applied")
struct ThemeOverridesTests {

    private func color(_ red: Double, _ green: Double, _ blue: Double) throws -> SRGBColor {
        try #require(SRGBColor(red: red, green: green, blue: blue))
    }

    @Test func noOverridesIsTheStandardTheme() {
        #expect(ThemeOverrides().isEmpty)
        #expect(SyntaxTheme(overrides: ThemeOverrides()) == .standard)
    }

    @Test func overridesSurviveTheirSavedText() throws {
        var overrides = ThemeOverrides()
        overrides[.comment, .light] = try color(0.1, 0.2, 0.3)
        overrides[.bracketPair, .dark] = try color(1, 0, 0.5)
        let read = try #require(ThemeOverrides(rawValue: overrides.rawValue))
        #expect(read == overrides)
        #expect(read[.comment, .light] == (try color(0.1, 0.2, 0.3)))
        #expect(read[.comment, .dark] == nil)
    }

    @Test func theSavedTextIsVersionedAndTheSameForTheSameColors() throws {
        var first = ThemeOverrides(), second = ThemeOverrides()
        first[.string, .dark] = try color(0, 1, 0)
        first[.comment, .light] = try color(1, 1, 1)
        second[.comment, .light] = try color(1, 1, 1)
        second[.string, .dark] = try color(0, 1, 0)
        #expect(first.rawValue == second.rawValue)
        #expect(first.rawValue.hasPrefix("{"))
        #expect(first.rawValue.contains("\"schemaVersion\":1"))
    }

    /// Equal colors are equal however they were saved, and the saved text
    /// is the same each time it is made.
    @Test func equalityIsByColorsNotBySavedText() throws {
        var overrides = ThemeOverrides()
        overrides[.comment, .light] = try color(1, 1, 1)
        overrides[.string, .dark] = try color(0, 1, 0)
        let texts = Set((0 ..< 20).map { _ in overrides.rawValue })
        #expect(texts.count == 1)
        let copies = (0 ..< 20).compactMap { _ in ThemeOverrides(rawValue: overrides.rawValue) }
        #expect(copies.count == 20 && copies.allSatisfy { $0 == overrides })
        #expect(SyntaxTheme(overrides: overrides) == SyntaxTheme(overrides: overrides))
    }

    @Test func settingNilRestoresTheStandardColor() throws {
        var overrides = ThemeOverrides()
        overrides[.keyword, .light] = try color(0, 0, 0)
        overrides[.keyword, .light] = nil
        #expect(overrides.isEmpty)
    }

    @Test(arguments: [
        "",                                                                          // empty
        "not json",
        "{\"schemaVersion\":2,\"colors\":[]}",                                       // a later version
        "{\"colors\":[]}",                                                           // no version
        "{\"schemaVersion\":1,\"colors\":[{\"slot\":\"nope\",\"appearance\":\"light\",\"color\":{\"red\":0,\"green\":0,\"blue\":0}}]}",
        "{\"schemaVersion\":1,\"colors\":[{\"slot\":\"comment\",\"appearance\":\"light\",\"color\":{\"red\":2,\"green\":0,\"blue\":0}}]}",
        "{\"schemaVersion\":1,\"colors\":[{\"slot\":\"comment\",\"appearance\":\"light\",\"color\":{\"red\":-0.1,\"green\":0,\"blue\":0}}]}",
    ])
    func unreadableSavedTextIsRefused(_ text: String) {
        #expect(ThemeOverrides(rawValue: text) == nil)
    }

    @Test func anEmptyListReadsAsNoOverrides() throws {
        #expect(try #require(ThemeOverrides(rawValue: "{\"schemaVersion\":1,\"colors\":[]}")).isEmpty)
    }

    @Test(arguments: [(-0.001, 0.0, 0.0), (0.0, 1.001, 0.0), (0.0, 0.0, .nan), (0.0, 0.0, .infinity)])
    func aComponentOutsideZeroToOneCantBeMade(_ red: Double, _ green: Double, _ blue: Double) {
        #expect(SRGBColor(red: red, green: green, blue: blue) == nil)
    }

    @Test func aChosenColorIsUsedInItsAppearanceOnly() throws {
        var overrides = ThemeOverrides()
        let chosen = try color(0.2, 0.4, 0.6)
        overrides[.comment, .light] = chosen
        let theme = SyntaxTheme(overrides: overrides)
        #expect(ThemeAppearance.light.resolve(theme.color(for: .comment)) == chosen)
        let standardDark = ThemeAppearance.dark.resolve(SyntaxTheme.standard.color(for: .comment))
        #expect(ThemeAppearance.dark.resolve(theme.color(for: .comment)) == standardDark)
        #expect(theme.color(for: .string) == SyntaxTheme.standard.color(for: .string))   // others untouched
        #expect(theme != .standard)
    }

    @Test func aHardToReadColorScoresBelowTheMinimum() throws {
        var overrides = ThemeOverrides()
        overrides[.comment, .light] = try color(0.95, 0.95, 0.95)    // near white on white
        overrides[.bracketPair, .dark] = try color(0.95, 0.95, 0.95) // light text over a light background
        let theme = SyntaxTheme(overrides: overrides)
        #expect(try #require(theme.contrast(for: .comment, in: .light)) < SyntaxTheme.minimumContrast)
        #expect(try #require(theme.contrast(for: .comment, in: .dark)) >= SyntaxTheme.minimumContrast)
        #expect(try #require(theme.contrast(for: .bracketPair, in: .dark)) < SyntaxTheme.minimumContrast)
    }

    @Test func theErrorKeepsItsUnderlineInAChosenColor() throws {
        var overrides = ThemeOverrides()
        overrides[.error, .light] = try color(0, 0.5, 0)
        let attributes = SyntaxTheme(overrides: overrides).attributes(for: .error, font: EditorStyle.standard.font,
                                                                      textColor: .textColor)
        #expect(attributes[.underlineStyle] != nil)
    }
}
