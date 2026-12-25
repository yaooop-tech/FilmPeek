import SwiftUI
import AppKit
import OSLog

enum CardLayout { static let width: CGFloat = 224 }

private final class LookupPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    // NSTextField's field editor consumes arrow keys before SwiftUI onKeyPress.
    // Leave marked text and modified arrows to the input method and text editor.
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 125 || event.keyCode == 126,
           event.modifierFlags.intersection([.control, .option, .shift, .command]).isEmpty,
           let editor = firstResponder as? NSTextView, !editor.hasMarkedText(),
           LookupStore.shared.selected == nil, !LookupStore.shared.candidates.isEmpty {
            LookupStore.shared.moveHighlight(event.keyCode == 125 ? 1 : -1)
            return
        }
        super.sendEvent(event)
    }
    override func cancelOperation(_ sender: Any?) { WindowRouter.shared.dismiss() }
}

@MainActor final class WindowRouter: NSObject, NSWindowDelegate {
    static let shared = WindowRouter()
    private(set) var window: NSPanel?
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var deactivateObserver: NSObjectProtocol?
    private let logger = Logger(subsystem: "com.yaooop.FilmPeek", category: "FloatingCard")
    private func createPanel() -> NSPanel {
        let panel = LookupPanel(contentRect: NSRect(x: 0, y: 0, width: CardLayout.width, height: 84), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.title = "影分快查"
        panel.isReleasedWhenClosed = false
        panel.isRestorable = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        panel.animationBehavior = .utilityWindow
        panel.delegate = self
        let hosting = NSHostingView(rootView: ContentView(store: LookupStore.shared))
        hosting.sizingOptions = []
        panel.contentView = hosting
        window = panel
        deactivateObserver = NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { WindowRouter.shared.dismiss() }
        }
        return panel
    }
    func present(nearPointer: Bool = true) {
        Standby.shared.activateUI()
        LookupStore.shared.allowsAutomaticReader = true
        let panel = window ?? createPanel()
        let pointer = NSEvent.mouseLocation
        if let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main {
            let area = screen.visibleFrame.insetBy(dx: 10, dy: 10)
            let x = nearPointer ? pointer.x + 12 : area.midX - panel.frame.width / 2
            let top = nearPointer ? pointer.y - 8 : area.midY + panel.frame.height / 2
            panel.setFrameOrigin(NSPoint(x: min(max(x, area.minX), area.maxX - panel.frame.width),
                                         y: min(max(top - panel.frame.height, area.minY), area.maxY - panel.frame.height)))
        }
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        // SwiftUI may set FocusState before this nonactivating panel becomes key.
        // Focus the actual text control once the new query view has been laid out.
        DispatchQueue.main.async { [weak panel] in
            guard let panel, panel.isVisible, LookupStore.shared.selected == nil,
                  let field = Self.queryField(in: panel.contentView) else { return }
            panel.makeFirstResponder(field)
            field.selectText(nil)
            self.logger.info("Query field ready; focused \(panel.firstResponder === field.currentEditor() && field.currentEditor() != nil)")
        }
        installClickMonitors()
        logger.info("Card presented; visible \(panel.isVisible)")
    }
    private static func queryField(in view: NSView?) -> NSTextField? {
        guard let view else { return nil }
        if let field = view as? NSTextField, field.isEditable { return field }
        for child in view.subviews { if let field = queryField(in: child) { return field } }
        return nil
    }
    func resize(height: CGFloat) {
        guard let panel = window, height.isFinite, height > 0, abs(panel.frame.height - height) > 0.5 else { return }
        let top = panel.frame.maxY
        var frame = panel.frame
        frame.size = NSSize(width: CardLayout.width, height: ceil(height))
        frame.origin.y = top - frame.height
        if let area = panel.screen?.visibleFrame.insetBy(dx: 10, dy: 10) { frame.origin.y = max(area.minY, min(frame.origin.y, area.maxY - frame.height)) }
        panel.setFrame(frame, display: true)
        logger.info("Card resized to \(frame.width) × \(frame.height); host height \(panel.contentView?.bounds.height ?? 0)")
    }
    func dismiss() {
        guard let panel = window else { return }
        panel.orderOut(nil)
        logger.info("Card dismissed; visible \(self.window?.isVisible ?? false)")
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor); self.globalMonitor = nil }
        if let localMonitor { NSEvent.removeMonitor(localMonitor); self.localMonitor = nil }
        if let deactivateObserver { NotificationCenter.default.removeObserver(deactivateObserver); self.deactivateObserver = nil }
        panel.delegate = nil
        window = nil
        // Detach on the next turn so SwiftUI can finish handling Escape / menu actions.
        DispatchQueue.main.async { panel.contentView = nil; panel.close() }
        LookupStore.shared.cardDismissed()
        Standby.shared.schedule()
    }
    private func installClickMonitors() {
        guard globalMonitor == nil else { return }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { _ in
            MainActor.assumeIsolated { WindowRouter.shared.dismiss() }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] event in
            // The independent reader stays movable without dismissing the score card.
            if event.window == nil || (event.window?.level.rawValue ?? 0) >= NSWindow.Level.popUpMenu.rawValue { return event }
            if let self, event.window !== self.window, event.window !== BrowserWindowRouter.shared.window { self.dismiss() }
            return event
        }
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { dismiss(); return false }
}

/// A title-only drag region; rating rows keep their whole click target.
struct PanelDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { DragView() }
    func updateNSView(_ view: NSView, context: Context) {}
    private final class DragView: NSView {
        override var mouseDownCanMoveWindow: Bool { true }
        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
}
