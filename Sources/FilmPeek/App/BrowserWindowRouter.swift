import AppKit
import Combine
import SwiftUI
import OSLog

/// A separate top-level window, never a sheet or a child of the score card.
@MainActor final class BrowserWindowRouter: NSObject, NSWindowDelegate {
    static let shared = BrowserWindowRouter()
    private(set) var window: NSWindow?
    private var subscription: AnyCancellable?
    private var displayedID: UUID?
    private let logger = Logger(subsystem: "com.yaooop.FilmPeek", category: "DetailWindow")

    func start() {
        subscription = LookupStore.shared.$browserRequest.receive(on: DispatchQueue.main).sink { [weak self] request in
            self?.update(request)
        }
    }
    private func update(_ request: WebReadRequest?) {
        guard let request else {
            if LookupStore.shared.browserRequest == nil {
                close()
                LookupStore.shared.stopUnusedWork()
                Standby.shared.schedule()
            }
            return
        }
        guard request.id != displayedID, LookupStore.shared.browserRequest?.id == request.id else { return }
        Standby.shared.cancel()
        close()
        displayedID = request.id
        let details = request.purpose == .details
        let reader = NSWindow(contentRect: NSRect(x: 0, y: 0, width: details ? 560 : 720, height: details ? 600 : 540),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        reader.title = "\(request.site.title) · \(request.title)"
        reader.isReleasedWhenClosed = false
        reader.isRestorable = false
        reader.tabbingMode = .disallowed
        reader.minSize = NSSize(width: details ? 440 : 480, height: details ? 400 : 380)
        reader.delegate = self
        if details {
            reader.contentView = NSHostingView(rootView: DoubanDetailView(url: request.url))
        } else {
            reader.contentView = NSHostingView(rootView: BrowserReadingView(request: request,
                onResult: { LookupStore.shared.acceptBrowserRating($0, request: request) },
                onClose: { LookupStore.shared.browserRequest = nil }))
        }
        window = reader
        let restored = details && reader.setFrameUsingName("DoubanDetails")
        if details { reader.setFrameAutosaveName("DoubanDetails") }
        if restored {
            let screen = NSScreen.screens.first(where: { $0.visibleFrame.intersects(reader.frame) }) ?? NSScreen.main
            if let screen {
                let area = screen.visibleFrame.insetBy(dx: 16, dy: 16)
                var frame = reader.frame
                frame.size.width = min(frame.width, area.width); frame.size.height = min(frame.height, area.height)
                frame.origin.x = max(area.minX, min(frame.minX, area.maxX - frame.width))
                frame.origin.y = max(area.minY, min(frame.minY, area.maxY - frame.height))
                reader.setFrame(frame, display: false)
            }
        } else if let card = WindowRouter.shared.window, let screen = card.screen {
            let area = screen.visibleFrame.insetBy(dx: 16, dy: 16)
            let x = card.frame.maxX + 16 + reader.frame.width <= area.maxX ? card.frame.maxX + 16 : card.frame.minX - reader.frame.width - 16
            reader.setFrameOrigin(NSPoint(x: max(area.minX, min(x, area.maxX - reader.frame.width)),
                                          y: max(area.minY, min(card.frame.maxY - reader.frame.height, area.maxY - reader.frame.height))))
        } else { reader.center() }
        if request.automatic && details { reader.orderFront(nil) }
        else if !request.automatic { reader.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
        logger.info("Browser window presented; details \(details), automatic \(request.automatic), visible \(reader.isVisible), parent \(reader.parent != nil), width \(reader.frame.width)")
    }
    private func close() {
        let previous = window
        previous?.delegate = nil
        previous?.orderOut(nil)
        previous?.contentView = nil
        previous?.close()
        window = nil
        displayedID = nil
    }
    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === window else { return }
        LookupStore.shared.browserRequest = nil
    }
}
