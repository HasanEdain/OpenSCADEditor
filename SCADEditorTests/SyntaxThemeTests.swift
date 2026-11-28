import AppKit
import Testing
@testable import SCADEditor

/// The palette is readable in light and dark mode, and what color alone
/// can't tell apart has a second cue.
@MainActor
@Suite("Syntax theme — readable colors, and a cue besides color")
struct SyntaxThemeTests {

    /// WCAG AA for text.
    private static let minimumContrast = 4.5
    private static let appearances: [NSAppearance.Name] = [.aqua, .darkAqua]

    /// `color` resolved in `appearance`, as sRGB components.
    private func components(_ color: NSColor, in appearance: NSAppearance.Name) -> (Double, Double, Double)? {
        var resolved: NSColor?
        NSAppearance(named: appearance)?.performAsCurrentDrawingAppearance {
            resolved = color.usingColorSpace(.sRGB)
        }
        return resolved.map { (Double($0.redComponent), Double($0.greenComponent), Double($0.blueComponent)) }
    }

    /// WCAG's relative luminance and contrast ratio.
    private func contrast(_ first: NSColor, _ second: NSColor, in appearance: NSAppearance.Name) -> Double {
        guard let a = components(first, in: appearance), let b = components(second, in: appearance) else { return 0 }
        func channel(_ value: Double) -> Double { value <= 0.040_45 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        func luminance(_ c: (Double, Double, Double)) -> Double {
            0.2126 * channel(c.0) + 0.7152 * channel(c.1) + 0.0722 * channel(c.2)
        }
        let (lighter, darker) = (max(luminance(a), luminance(b)), min(luminance(a), luminance(b)))
        return (lighter + 0.05) / (darker + 0.05)
    }

    @Test(arguments: HighlightStyle.allCases)
    func everyColorIsNamedInTheCatalog(_ style: HighlightStyle) {
        #expect(NSColor(named: SyntaxTheme.colorName(for: style)) != nil)
    }

    @Test(arguments: HighlightStyle.allCases)
    func everyStyleIsReadableOnTheEditorsBackground(_ style: HighlightStyle) {
        for appearance in Self.appearances {
            let ratio = contrast(SyntaxTheme.color(for: style), .textBackgroundColor, in: appearance)
            #expect(ratio >= Self.minimumContrast, "\(style) in \(appearance.rawValue): \(ratio)")
        }
    }

    /// The pair's brackets are plain text over its background.
    @Test func theBracketPairIsReadableOverItsBackground() {
        #expect(NSColor(named: SyntaxTheme.bracketPairColorName) != nil)
        for appearance in Self.appearances {
            let ratio = contrast(.textColor, SyntaxTheme.bracketPairBackground, in: appearance)
            #expect(ratio >= Self.minimumContrast, "in \(appearance.rawValue): \(ratio)")
        }
    }

    /// An error token and a string are both red; a comment is green-gray
    /// beside them. Each that a red–green reader could confuse has its own
    /// non-color cue.
    @Test func whatRedOrGreenCouldConfuseHasAnotherCue() {
        #expect(SyntaxTheme.isUnderlined(.error) && SyntaxTheme.traits(for: .error).contains(.boldFontMask))
        #expect(!SyntaxTheme.isUnderlined(.string) && SyntaxTheme.traits(for: .string).isEmpty)
        #expect(SyntaxTheme.traits(for: .comment) == .italicFontMask)
        #expect(SyntaxTheme.traits(for: .keyword) == .boldFontMask)
        let underlined = HighlightStyle.allCases.filter(SyntaxTheme.isUnderlined)
        #expect(underlined == [.error])                                    // nothing else looks like one
    }

    @Test func plainTextHasTheEditorsFontAndColor() {
        let font = EditorStyle.standard.font
        let plain = SyntaxTheme.attributes(for: nil, font: font, textColor: .textColor)
        #expect(plain[.font] as? NSFont == font)
        #expect(plain[.underlineStyle] == nil)
        let error = SyntaxTheme.attributes(for: .error, font: font, textColor: .textColor)
        #expect((error[.font] as? NSFont).map { NSFontManager.shared.traits(of: $0).contains(.boldFontMask) } == true)
        #expect(error[.underlineStyle] as? Int == NSUnderlineStyle.single.union(.patternDot).rawValue)
    }
}
