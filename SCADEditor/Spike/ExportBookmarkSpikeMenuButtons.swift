#if DEBUG
import SwiftUI

/// The Debug menu's two Export Bookmark Spike items: Choose…, then Write
/// Again after a relaunch. Each appends its findings to the report and shows them.
struct ExportBookmarkSpikeMenuButtons: View {

    var body: some View {
        Button(ExportBookmarkSpike.chooseTitle) { report(ExportBookmarkSpike.chooseTitle, ExportBookmarkSpike.choose()) }
        Button(ExportBookmarkSpike.writeTitle) { report(ExportBookmarkSpike.writeTitle, ExportBookmarkSpike.writeAgain()) }
    }

    private func report(_ title: String, _ lines: [String]) {
        var report = SpikeReport(fileName: ExportBookmarkSpike.reportName)
        lines.forEach { report.add($0) }
        SpikeAlert.show(title, lines)
    }
}

#Preview {
    ExportBookmarkSpikeMenuButtons()
}
#endif
