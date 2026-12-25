import AppKit
import Carbon
import OSLog
import FilmCore
import FilmShortcut

@main @MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private let logger = Logger(subsystem: "com.yaooop.FilmPeek", category: "Services")
    private var receivedOpen = false

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        NSApp.servicesProvider = self
        NSUpdateDynamicServices()
        Standby.shared.start()
        if Standby.showsIcon { Standby.shared.activateUI() }
    }
    func applicationDidFinishLaunching(_ notification: Notification) {
        if Standby.shared.isColdStart {
            Standby.shared.acknowledgeLaunch()
            return
        }
        let event = NSAppleEventManager.shared().currentAppleEvent
        let login = event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == keyAELaunchedAsLogInItem ||
            event?.paramDescriptor(forKeyword: AEKeyword(keyAELaunchedAsLogInItem)) != nil
        let interactive = notification.userInfo?[NSApplication.launchIsDefaultUserInfoKey] as? Bool ?? true
        if !receivedOpen, !login, interactive {
            GlobalHotKey.shared.showQuery()
        } else { Standby.shared.schedule() }
    }
    @objc(lookupSelection:userData:error:)
    func lookupSelection(_ pasteboard: NSPasteboard, userData: String?, error: AutoreleasingUnsafeMutablePointer<NSString?>) {
        guard let text = pasteboard.string(forType: .string), !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            error.pointee = "请先选中影视名称。"; return
        }
        receivedOpen = true
        logger.info("Received selected text via macOS Services")
        WindowRouter.shared.present(nearPointer: true)
        LookupStore.shared.search(text)
    }
    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls where url.scheme == "filmpeek" {
            switch url.host {
            case "query":
                receivedOpen = true
                GlobalHotKey.shared.showQuery()
            case "settings":
                receivedOpen = true
                Standby.shared.activateUI()
                AppControls.shared.settings()
            case "lookup":
                guard let title = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "title" })?.value,
                      (try? MediaQuery(title)) != nil else { continue }
                receivedOpen = true
                WindowRouter.shared.present(nearPointer: true)
                LookupStore.shared.search(title)
            default: continue
            }
        }
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        GlobalHotKey.shared.showQuery()
        return false
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
    func applicationWillTerminate(_ notification: Notification) { Standby.shared.stopIfQuitting() }
}
