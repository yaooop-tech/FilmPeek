import SafariServices
import AppKit

@objc(SafariExtensionHandler)
final class SafariExtensionHandler: NSObject, NSExtensionRequestHandling {
    func beginRequest(with context: NSExtensionContext) {
        guard let item = context.inputItems.first as? NSExtensionItem,
              let message = item.userInfo?[SFExtensionMessageKey] as? [String: Any],
              message["action"] as? String == "lookup",
              let input = message["title"] as? String else {
            context.completeRequest(returningItems: nil); return
        }
        let title = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 120 else { context.completeRequest(returningItems: nil); return }
        var url = URLComponents()
        url.scheme = "filmpeek"; url.host = "lookup"
        url.queryItems = [URLQueryItem(name: "title", value: title)]
        guard let destination = url.url else { context.completeRequest(returningItems: nil); return }
        DispatchQueue.main.async {
            let opened = NSWorkspace.shared.open(destination)
            let reply = NSExtensionItem()
            reply.userInfo = [SFExtensionMessageKey: ["opened": opened]]
            context.completeRequest(returningItems: [reply])
        }
    }
}
