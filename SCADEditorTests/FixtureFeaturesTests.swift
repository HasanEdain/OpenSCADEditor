import Testing
@testable import SCADEditor

/// A fixture's `// features:` comment, read as `golden.sh` reads it.
@Suite("Fixtures — the experimental features a fixture is for")
struct FixtureFeaturesTests {

    @Test func aFixtureWithoutTheCommentNamesNone() {
        #expect(FixtureFeatures.named(in: "cube(1);\n").isEmpty)
        #expect(FixtureFeatures.named(in: "").isEmpty)
    }

    @Test func oneFeatureIsReadAnywhereInTheFile() {
        #expect(FixtureFeatures.named(in: "cube(1);\n// features: import-function\n") == ["import-function"])
        #expect(FixtureFeatures.named(in: "x = 1; //features:lazy-union") == ["lazy-union"])
    }

    @Test func severalAreSplitByCommasWithSpacesAndEmptiesDropped() {
        #expect(FixtureFeatures.named(in: "// features: import-function ,object-function, ,\n")
                == ["import-function", "object-function"])
    }

    @Test func aFeatureNamedTwiceIsNamedOnce() {
        #expect(FixtureFeatures.named(in: "// features: roof\n// features: roof, textmetrics\n") == ["roof", "textmetrics"])
    }

    @Test func theFlagsEnableEach() {
        #expect(FixtureFeatures.flags(for: "// features: a, b") == ["--enable=a", "--enable=b"])
    }

    /// Only a line comment saying exactly `features:` counts.
    @Test func otherCommentsDontCount() {
        #expect(FixtureFeatures.named(in: "// the features: none here\n/* features: roof */\n").isEmpty)
    }
}
