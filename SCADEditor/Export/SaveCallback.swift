import AppKit

/// Receives `NSDocument`'s `didSave` callback, which reports by selector,
/// and hands it on. It keeps itself alive through the save's `contextInfo`
/// (`retainedContext`) until the callback releases it, as `NSDocument`
/// doesn't keep its delegate, and always calls back, a cancelled panel included.
final class SaveCallback: NSObject {

    private let done: (Bool) -> Void

    init(_ done: @escaping (Bool) -> Void) {
        self.done = done
    }

    /// The selector `NSDocument` sends: `document:didSave:contextInfo:`.
    static let selector = #selector(SaveCallback.document(_:didSave:contextInfo:))

    /// This callback, retained until it fires, to pass as `contextInfo`.
    var retainedContext: UnsafeMutableRawPointer {
        Unmanaged.passRetained(self).toOpaque()
    }

    @objc func document(_ document: NSDocument, didSave: Bool, contextInfo: UnsafeMutableRawPointer?) {
        done(didSave)
        if let contextInfo { Unmanaged<SaveCallback>.fromOpaque(contextInfo).release() }
    }
}
