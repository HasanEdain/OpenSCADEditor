import AppKit
import os

/// The customizer's controls write their values into the file
/// (`CustomizerEdit`) through the text view, so the document and undo see an
/// ordinary edit. A whole action is one undo step. A drag is written as it
/// moves with undo registration off, and at its end the text goes back to
/// the value it started from, still unrecorded, and the final value is
/// written once, recorded: one undo step for the whole drag, as AppKit's
/// run-loop undo groups can't span the drag's events.
extension SourceTextCoordinator {

    func attachCustomizer(_ customizer: CustomizerEditor) {
        customizer.apply = { [weak self] name, value, phase in self?.setParameter(name, to: value, phase: phase) }
    }

    func setParameter(_ name: String, to value: CustomizerParameter.Value, phase: CustomizerPhase) {
        guard let textView else { return }
        switch phase {
        case .whole:
            writeParameter(name, value, recorded: true)
        case .dragging:
            if customizerDrag?.name != name {
                customizerDrag = (name, CustomizerEdit.value(of: name, in: textView.string))
            }
            writeParameter(name, value, recorded: false)
        case .dragEnded:
            if let drag = customizerDrag, drag.name == name, let start = drag.value {
                writeParameter(name, start, recorded: false)
            }
            customizerDrag = nil
            writeParameter(name, value, recorded: true)
        }
    }

    private func writeParameter(_ name: String, _ value: CustomizerParameter.Value, recorded: Bool) {
        guard let textView else { return }
        guard let replacements = CustomizerEdit.replacements(setting: name, to: value, in: textView.string) else {
            Self.customizerLogger.notice("\(name, privacy: .public) is no longer a parameter of the file; its control wrote nothing")
            return
        }
        guard !replacements.isEmpty else { return }
        let undo = textView.undoManager
        if !recorded { undo?.disableUndoRegistration() }
        defer { if !recorded { undo?.enableUndoRegistration() } }
        _ = replace(replacements.map(\.range), with: replacements.map(\.text), actionName: "Set \(name)") { selection in
            Self.moved(selection, by: replacements)
        }
    }

    /// `selection` kept on the same text after `replacements`, each before it moving it by its change in length.
    static func moved(_ selection: NSRange, by replacements: [CustomizerEdit.Replacement]) -> NSRange {
        let shift = replacements.filter { NSMaxRange($0.range) <= selection.location }
            .reduce(0) { $0 + ($1.text as NSString).length - $1.range.length }
        return NSRange(location: selection.location + shift, length: selection.length)
    }

    private static let customizerLogger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "customizer")
}
