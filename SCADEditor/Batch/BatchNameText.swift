import Darwin
import Foundation
import os

/// Which characters a batch's names replace, taken from the C library call
/// `Tools/scad-batch`'s zsh makes for `[:cntrl:]`, in the same `en_US.UTF-8`
/// locale the script sets, so the app and the script replace alike by
/// construction. macOS's table differs from Unicode's control category
/// (U+200B is a control character to `iswcntrl`), so Swift's own would drift.
nonisolated enum BatchNameText {

    private static let logger = Logger(subsystem: "com.npcdevelopment.scadeditor", category: "batch")
    /// The locale whose character classes the script uses.
    private static let localeName = "en_US.UTF-8"

    /// The locale, made once and never freed; a C handle that's only read,
    /// so sharing it across threads is safe. `nil` when it can't be made,
    /// and Unicode's control category stands in, logged.
    nonisolated(unsafe) private static let locale: locale_t? = {
        let made = newlocale(LC_CTYPE_MASK, localeName, nil)
        if made == nil {
            logger.error("can't make the \(localeName, privacy: .public) locale; batch names fall back to Unicode's control category")
        }
        return made
    }()

    /// Whether the script's `[:cntrl:]` matches `scalar`.
    static func isControl(_ scalar: Unicode.Scalar) -> Bool {
        guard let locale else { return scalar.properties.generalCategory == .control }
        // Swift sees `iswcntrl`, not `iswcntrl_l`, so the locale is this
        // thread's for the call, the thread's own restored after.
        let previous = uselocale(locale)
        defer { uselocale(previous) }
        return iswcntrl(wint_t(bitPattern: scalar.value)) != 0
    }
}
