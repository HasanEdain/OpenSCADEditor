#if DEBUG
import Foundation

/// A secondary item (`box.json`, `box.stl`) presented beside the primary
/// the user opened (`box.scad`): the sandbox lets a coordinator working for
/// it reach the secondary when the app declares its type a related item
/// (`NSIsRelatedItemType`). For `spike-related-file`.
nonisolated final class RelatedFilePresenter: NSObject, NSFilePresenter {

    let presentedItemURL: URL?
    let primaryPresentedItemURL: URL?
    let presentedItemOperationQueue = OperationQueue()

    init(secondary: URL, primary: URL) {
        presentedItemURL = secondary
        primaryPresentedItemURL = primary
        super.init()
    }
}
#endif
