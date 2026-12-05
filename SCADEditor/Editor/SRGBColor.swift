import AppKit

/// An opaque color as sRGB components, each in 0…1: what a theme override
/// saves. A component out of range can't be made, nor decoded.
nonisolated struct SRGBColor: Hashable, Codable, Sendable {

    static let components = 0.0 ... 1.0

    let red: Double
    let green: Double
    let blue: Double

    init?(red: Double, green: Double, blue: Double) {
        guard [red, green, blue].allSatisfy(Self.components.contains) else { return nil }
        self.init(checked: red, green, blue)
    }

    /// Components already known to be in 0…1; only for constants here.
    private init(checked red: Double, _ green: Double, _ blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// Every component 1, in range by construction.
    static let white = SRGBColor(checked: 1, 1, 1)

    /// `color`'s components, resolved in the current drawing appearance;
    /// its opacity is dropped. `nil` if it has no sRGB form.
    init?(_ color: NSColor) {
        guard let srgb = color.usingColorSpace(.sRGB) else { return nil }
        let clamp = { (value: CGFloat) in min(max(Double(value), Self.components.lowerBound), Self.components.upperBound) }
        self.init(red: clamp(srgb.redComponent), green: clamp(srgb.greenComponent), blue: clamp(srgb.blueComponent))
    }

    var nsColor: NSColor { NSColor(srgbRed: red, green: green, blue: blue, alpha: 1) }

    private enum CodingKeys: String, CodingKey { case red, green, blue }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let red = try container.decode(Double.self, forKey: .red)
        let green = try container.decode(Double.self, forKey: .green)
        let blue = try container.decode(Double.self, forKey: .blue)
        guard let color = SRGBColor(red: red, green: green, blue: blue) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "a color component is outside 0…1"))
        }
        self = color
    }

    /// WCAG's relative luminance.
    var luminance: Double {
        func channel(_ value: Double) -> Double { value <= 0.040_45 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4) }
        return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
    }

    /// WCAG's contrast ratio between two colors, 1…21.
    func contrast(with other: SRGBColor) -> Double {
        let (lighter, darker) = (max(luminance, other.luminance), min(luminance, other.luminance))
        return (lighter + 0.05) / (darker + 0.05)
    }
}
