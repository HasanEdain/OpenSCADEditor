import AppKit
import MeshViewKit
import SwiftUI
import Testing
@testable import SCADEditor

/// The model view's axes and grid as chosen in Settings: on and white to
/// start, saved as versioned JSON, read back exactly, refused when
/// unreadable, and handed to MeshViewKit as its style.
@Suite("Model axes preferences — shown, colored, saved")
struct ModelAxesPreferencesTests {

    private func color(_ red: Double, _ green: Double, _ blue: Double) throws -> SRGBColor {
        try #require(SRGBColor(red: red, green: green, blue: blue))
    }

    private func changed() throws -> ModelAxesPreferences {
        var preferences = ModelAxesPreferences()
        preferences.showsAxes = false
        preferences.axesColor = try color(0.1, 0.2, 0.3)
        preferences.gridColor = try color(1, 0, 0.5)
        return preferences
    }

    // MARK: Defaults

    @Test func bothAreShownInWhiteToStart() {
        let preferences = ModelAxesPreferences()
        #expect(preferences.showsAxes && preferences.showsGrid)
        #expect(preferences.axesColor == .white && preferences.gridColor == .white)
        #expect(preferences.isDefault)
    }

    @Test func anyChangeIsNotTheDefault() throws {
        var hidden = ModelAxesPreferences()
        hidden.showsGrid = false
        #expect(!hidden.isDefault)
        #expect(!(try changed()).isDefault)
    }

    // MARK: Saving

    @Test func choicesSurviveTheirSavedText() throws {
        let preferences = try changed()
        #expect(ModelAxesPreferences(rawValue: preferences.rawValue) == preferences)
    }

    @Test func theSavedTextIsVersionedAndTheSameForTheSameChoices() throws {
        let text = try changed().rawValue
        #expect(text == (try changed()).rawValue)
        #expect(text.contains("\"schemaVersion\":1"))
    }

    @Test(arguments: ["", "not json", "{}", "{\"schemaVersion\":1}", "ü"])
    func unreadableTextIsRefused(_ text: String) {
        #expect(ModelAxesPreferences(rawValue: text) == nil)
    }

    @Test func anotherSchemaVersionIsRefused() throws {
        let text = try changed().rawValue.replacingOccurrences(of: "\"schemaVersion\":1", with: "\"schemaVersion\":2")
        #expect(ModelAxesPreferences(rawValue: text) == nil)
    }

    @Test func aColorOutOfRangeIsRefused() throws {
        let text = try changed().rawValue.replacingOccurrences(of: "\"blue\":0.5", with: "\"blue\":2")
        #expect(text != (try changed()).rawValue)
        #expect(ModelAxesPreferences(rawValue: text) == nil)
    }

    // MARK: MeshViewKit's style

    @Test func theStyleShowsWhatWasChosen() throws {
        let style = try changed().style
        #expect(!style.showsAxes && style.showsGrid)
    }

    @Test func theStyleCarriesTheChosenColors() throws {
        let preferences = try changed()
        let axes = try #require(SRGBColor(NSColor(preferences.style.axesColor)))
        let grid = try #require(SRGBColor(NSColor(preferences.style.gridColor)))
        #expect(abs(axes.red - 0.1) < 1e-6 && abs(axes.green - 0.2) < 1e-6 && abs(axes.blue - 0.3) < 1e-6)
        #expect(abs(grid.red - 1) < 1e-6 && abs(grid.blue - 0.5) < 1e-6)
    }
}
