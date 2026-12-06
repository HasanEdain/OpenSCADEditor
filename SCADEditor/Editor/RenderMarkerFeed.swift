import Foundation

/// The last finished render's messages and the text it rendered, for the
/// editor: it places them again only when `generation` changes (each
/// finished render), so markers it has moved or dropped with edits since
/// aren't brought back.
struct RenderMarkerFeed {
    let generation: Int
    let messages: RenderMessages
    let text: String

    static let none = RenderMarkerFeed(generation: 0, messages: .none, text: "")
}
