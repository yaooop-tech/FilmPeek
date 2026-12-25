import AppKit
import OSLog
import FilmCore

/// When all UI is closed, transition to a fresh, windowless instance of this same signed
/// application. Acknowledgment is tied to both a unique handoff and the new process ID.
/// This releases SwiftUI and WebKit caches that survive even after destroying their views.
@MainActor final class Standby: NSObject {
    static let shared = Standby()
    static let iconKey = "showMenuBarIcon"
    static var showsIcon: Bool { UserDefaults.standard.bool(forKey: iconKey) }
    private static let response = Notification.Name("com.yaooop.FilmPeek.standby.ready")
    private let log = Logger(subsystem: "com.yaooop.FilmPeek", category: "Standby")
    private var delay: Task<Void, Never>?
    private var timeout: Task<Void, Never>?
    private var ticket: String?
    private var pendingApp: NSRunningApplication?
    private var readyPID: pid_t?
    private var settingsOpen = false
    private var maintenanceCount = 0
    private var transferring = false
    private(set) var uiLoaded = false
    private var coldToken: String?
    var handingOff: Bool { ticket != nil }
    var isColdStart: Bool { coldToken != nil }
    func start() {
        DistributedNotificationCenter.default().addObserver(self, selector: #selector(listenerReady(_:)),
                                                             name: Self.response, object: nil, suspensionBehavior: .deliverImmediately)
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "--standby"), i + 1 < args.count, UUID(uuidString: args[i+1]) != nil {
            coldToken = args[i+1]
        }
        GlobalHotKey.shared.start()
    }
    func acknowledgeLaunch() {
        guard let coldToken else { return }
        let ready = GlobalHotKey.shared.isListening
        log.notice("Windowless launch; shortcut ready \(ready), menu icon \(Self.showsIcon)")
        DistributedNotificationCenter.default().postNotificationName(Self.response, object: coldToken,
            userInfo: ["pid": ProcessInfo.processInfo.processIdentifier, "ready": ready], deliverImmediately: true)
        if !ready && !uiLoaded { NSApp.terminate(nil) }
    }
    func activateUI() {
        cancel()
        guard !uiLoaded else { return }
        uiLoaded = true
        AppControls.shared.install()
        BrowserWindowRouter.shared.start()
        Task { await LookupStore.shared.restoreLastResult() }
        log.info("Interface loaded on demand")
    }
    func setSettingsOpen(_ open: Bool) {
        settingsOpen = open
        if open { cancel() } else { schedule() }
    }
    func beginMaintenance() { maintenanceCount += 1; cancel() }
    func endMaintenance() { maintenanceCount = max(0, maintenanceCount - 1); schedule() }
    func iconChanged() {
        if Self.showsIcon { cancel() } else { schedule() }
    }
    private var eligible: Bool {
        uiLoaded && !Self.showsIcon && !settingsOpen && maintenanceCount == 0 &&
        WindowRouter.shared.window?.isVisible != true && LookupStore.shared.browserRequest == nil &&
        BrowserWindowRouter.shared.window == nil && !GlobalHotKey.shared.isRecording
    }
    func schedule() {
        guard eligible, !handingOff, !transferring else { return }
        delay?.cancel()
        delay = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            guard let self, self.eligible else { return }
            self.delay = nil
            await self.prepare()
        }
    }
    func cancel() {
        delay?.cancel(); delay = nil
        if handingOff { abort() }
    }
    private func prepare() async {
        guard eligible, !handingOff else { return }
        let hotKey = GlobalHotKey.shared
        guard hotKey.isEnabled, hotKey.isListening else { return }
        let token = UUID().uuidString
        ticket = token
        await LookupStore.shared.saveLastResult()
        guard ticket == token, eligible else { if ticket == token { abort() }; return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = false; config.addsToRecentItems = false
        config.createsNewApplicationInstance = true
        config.arguments = ["--standby", token]
        // Carbon ordinary-key hotkeys are exclusive. Passive modifiers stay live until success.
        if !hotKey.shortcut.isModifierOnly { hotKey.yieldToStandby() }
        timeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(5)) } catch { return }
            guard let self, self.ticket == token else { return }
            self.log.error("Standby timed out; keeping existing shortcut")
            self.abort()
        }
        do {
            let app = try await NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: config)
            guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { abort(); return }
            guard ticket == token else { retireCancelledInstance(app); return }
            pendingApp = app
            commitIfReady()
        } catch {
            if ticket == token { log.error("Windowless launch failed"); abort() }
        }
    }
    @objc private func listenerReady(_ note: Notification) {
        guard let ticket, note.object as? String == ticket,
              let pid = (note.userInfo?["pid"] as? NSNumber)?.int32Value else { return }
        guard note.userInfo?["ready"] as? Bool == true else { abort(); return }
        readyPID = pid
        commitIfReady()
    }
    private func commitIfReady() {
        guard let pendingApp, readyPID == pendingApp.processIdentifier else { return }
        guard eligible, !pendingApp.isTerminated, pendingApp.bundleURL == Bundle.main.bundleURL else { abort(); return }
        transferring = true
        timeout?.cancel()
        GlobalHotKey.shared.yieldToStandby()
        log.notice("Windowless handoff confirmed; releasing UI")
        NSApp.terminate(nil)
    }
    private func abort() {
        timeout?.cancel(); timeout = nil; ticket = nil; readyPID = nil
        let other = pendingApp
        pendingApp = nil
        retireCancelledInstance(other)
    }
    private func retireCancelledInstance(_ other: NSRunningApplication?) {
        _ = other?.terminate()
        guard !handingOff, !transferring else { return }
        GlobalHotKey.shared.resumeForeground()
        if let other, !GlobalHotKey.shared.isListening {
            Task {
                for _ in 0..<40 where !other.isTerminated { try? await Task.sleep(for: .milliseconds(25)) }
                if !handingOff { GlobalHotKey.shared.resumeForeground() }
            }
        }
    }
    func stopIfQuitting() {
        guard !transferring else { return }
        delay?.cancel(); timeout?.cancel()
        _ = pendingApp?.terminate()
    }
}
