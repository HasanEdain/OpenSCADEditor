import Foundation
import Testing
@testable import SCADEditor

/// OpenSCAD's preferences file read as the experimental features it turns
/// on: only `feature.<name>` keys holding a real Boolean count.
@Suite("OpenSCAD features — read from its preferences file")
struct OpenSCADFeaturesTests {

    private func plist(_ settings: [String: Any], _ format: PropertyListSerialization.PropertyListFormat = .binary) throws -> Data {
        try PropertyListSerialization.data(fromPropertyList: settings, format: format, options: 0)
    }

    @Test(arguments: [PropertyListSerialization.PropertyListFormat.binary, .xml])
    func featuresTurnedOnAreReadSorted(format: PropertyListSerialization.PropertyListFormat) throws {
        let data = try plist(["feature.object-function": true, "feature.import-function": true,
                              "feature.roof": false, "lastOpenDirName": "/somewhere"], format)
        let features = try OpenSCADFeatures(propertyList: data)
        #expect(features.enabled == ["import-function", "object-function"])
        #expect(features.unreadable.isEmpty)
    }

    @Test func noFeatureKeysTurnNothingOn() throws {
        #expect(try OpenSCADFeatures(propertyList: plist([:])).enabled.isEmpty)
        #expect(try OpenSCADFeatures(propertyList: plist(["recentFileList": ["a.scad"]])).enabled.isEmpty)
    }

    @Test func aNameIsNotCheckedAgainstAKnownList() throws {
        // A feature a later OpenSCAD adds, or a non-ASCII one, passes through;
        // OpenSCAD itself warns of a name it doesn't know.
        let features = try OpenSCADFeatures(propertyList: plist(["feature.future-thing": true, "feature.öbject": true]))
        #expect(features.enabled == ["future-thing", "öbject"])
    }

    @Test func aKeyWithNoNameIsIgnored() throws {
        let features = try OpenSCADFeatures(propertyList: plist(["feature.": true]))
        #expect(features.enabled.isEmpty)
        #expect(features.unreadable.isEmpty)
    }

    @Test func aValueThatIsNotBooleanIsLeftOffAndReported() throws {
        // 1 and "true" are not Booleans: guessing could turn on a feature
        // OpenSCAD has off.
        let features = try OpenSCADFeatures(propertyList: plist(["feature.roof": 1, "feature.lazy-union": "true",
                                                                 "feature.vector-swizzle": true]))
        #expect(features.enabled == ["vector-swizzle"])
        #expect(features.unreadable == ["lazy-union", "roof"])
    }

    @Test func dataThatIsNotAPropertyListIsRefused() {
        #expect(throws: OpenSCADFeatures.ReadError.notPropertyList) { try OpenSCADFeatures(propertyList: Data()) }
        #expect(throws: OpenSCADFeatures.ReadError.notPropertyList) {
            try OpenSCADFeatures(propertyList: Data("not a plist {".utf8))
        }
    }

    @Test func aPropertyListThatIsNotSettingsIsRefused() throws {
        let array = try PropertyListSerialization.data(fromPropertyList: ["feature.roof"], format: .binary, options: 0)
        #expect(throws: OpenSCADFeatures.ReadError.notDictionary) { try OpenSCADFeatures(propertyList: array) }
    }
}
