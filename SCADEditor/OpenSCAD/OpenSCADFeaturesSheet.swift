import SwiftUI

/// Asked once, when a render's output says a built-in needs an
/// experimental feature that wasn't enabled and SCADEditor may not yet read
/// OpenSCAD's preferences: Grant Access… or Not Now.
struct OpenSCADFeaturesSheet: View {

    /// The built-ins OpenSCAD named, such as `import`.
    let builtins: [String]
    let grant: () -> Void
    let notNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Self.spacing) {
            Text("This file uses OpenSCAD’s experimental features")
                .font(.headline)
            Text("OpenSCAD said \(builtins.map { "‘\($0)’" }.formatted(.list(type: .and))) \(builtins.count == 1 ? "needs an experimental feature" : "need experimental features"). SCADEditor uses the ones you turn on in OpenSCAD’s Preferences › Features, but macOS lets it read them only with your permission. Grant Access opens that one file, already selected.")
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
            Text("You can grant or remove it later in Settings › Editor.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Not Now", action: notNow)
                    .keyboardShortcut(.cancelAction)
                Button("Grant Access…", action: grant)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: Self.width)
    }

    private static let spacing: CGFloat = 12
    private static let width: CGFloat = 440
}

#Preview("One built-in") {
    OpenSCADFeaturesSheet(builtins: ["import"], grant: {}, notNow: {})
}

#Preview("Several built-ins") {
    OpenSCADFeaturesSheet(builtins: ["import", "object", "has_key"], grant: {}, notNow: {})
}
