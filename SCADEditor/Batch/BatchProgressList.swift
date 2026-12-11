import SwiftUI

/// Each file of a batch and where it is: waiting, rendering, written,
/// failed with OpenSCAD's error, or stopped.
struct BatchProgressList: View {

    let files: [BatchFile]
    let states: [BatchFileState]

    private static let height: CGFloat = 240

    var body: some View {
        List(files.indices, id: \.self) { index in
            BatchProgressRow(fileName: files[index].fileName,
                             state: states.indices.contains(index) ? states[index] : .waiting)
        }
        .listStyle(.bordered)
        .frame(height: Self.height)
    }
}

#Preview("Running") {
    BatchProgressList(files: BatchProgressRow.previewFiles,
                      states: [.finished(.written), .rendering, .waiting, .finished(.failed(reason: "ERROR: Assertion '(size < 3)' failed in file box.scad, line 2"))])
        .padding().frame(width: 480)
}

#Preview("Stopped") {
    BatchProgressList(files: BatchProgressRow.previewFiles,
                      states: [.finished(.written), .finished(.stopped), .finished(.stopped), .finished(.stopped)])
        .padding().frame(width: 480)
}
