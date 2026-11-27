import Foundation
import Testing
@testable import SCADEditor

/// A `.scad` file reads and saves as exactly its bytes.
@Suite("Document text — a file's bytes, exactly")
struct SourceFileTextTests {

    static let files: [[UInt8]] = [
        [],
        Array("cube(10);\n".utf8),
        Array("a = 1;\r\nb = 2;\r\n".utf8),
        Array("x = 1;\ry = 2;".utf8),
        [0xEF, 0xBB, 0xBF] + Array("echo(\"é😀\");".utf8),
        Array("no newline at the end".utf8),
    ]

    @Test(arguments: files)
    func aFileSavesAsTheBytesItWasReadFrom(_ bytes: [UInt8]) throws {
        let text = try SourceFileText.text(from: Data(bytes))
        #expect(Array(SourceFileText.data(from: text)) == bytes)
    }

    @Test func aFileThatIsntUTF8IsRefused() {
        let latin1: [UInt8] = Array("echo(\"".utf8) + [0xE9] + Array("\");".utf8)
        #expect(throws: CocoaError(.fileReadInapplicableStringEncoding)) {
            try SourceFileText.text(from: Data(latin1))
        }
    }
}
