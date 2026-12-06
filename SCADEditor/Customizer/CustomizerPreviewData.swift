import Foundation

/// Parameters for the customizer views' previews, read from text by the
/// reader itself, so each preview shows what a real file gives. Not
/// Debug-only: a `#Preview` compiles in Release too.
enum CustomizerPreviewData {

    static let text = """
        /* [Body] */
        // Outer width in mm
        width = 40; // [10:5:100]
        height = 12.5; // 0.5
        teeth = 12; // [8, 12, 16]
        size = 2; // [1:Small, 2:Medium, 3:Large]
        rounded = true;
        /* [Label] */
        label = "lid"; // 8
        finish = "matte"; // [matte, gloss]
        offset = [0, 5, 2.5];
        corner = [1, 2]; // [0:10]
        cube(width);
        """

    static var parameters: [CustomizerParameter] {
        CustomizerReader.parameters(in: Parser.parse(SourceText(text)))
    }

    /// The parameter named `name`, for one control's preview.
    static func parameter(_ name: String) -> CustomizerParameter? {
        parameters.first { $0.name == name }
    }
}
