import Foundation
import IosProtectionCore

/// Loads dynamically synced Content Blocker rules from the shared App Group container,
/// falling back to the bundled baseline blockerList.json if not yet synced.
class ContentBlockerRequestHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        let store = AppGroupProtectionStore()
        let sharedURL = store.blockerListFileURL()
        let attachmentURL: URL?

        if let sharedURL, FileManager.default.fileExists(atPath: sharedURL.path) {
            attachmentURL = sharedURL
        } else {
            attachmentURL = Bundle.main.url(forResource: "blockerList", withExtension: "json")
        }

        guard let url = attachmentURL,
              let attachment = NSItemProvider(contentsOf: url) else {
            context.completeRequest(returningItems: [], completionHandler: nil)
            return
        }

        let item = NSExtensionItem()
        item.attachments = [attachment]
        context.completeRequest(returningItems: [item], completionHandler: nil)
    }
}
