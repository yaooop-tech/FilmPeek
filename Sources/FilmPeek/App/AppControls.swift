import AppKit
import SwiftUI
import OSLog

/// The status item is optional. The application menu and query gear work without it.
@MainActor final class AppControls: NSObject, NSMenuDelegate, NSWindowDelegate {
    static let shared = AppControls()
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private let log = Logger(subsystem: "com.yaooop.FilmPeek", category: "Menu")
    func install() {
        let main = NSMenu()
        func submenu(_ title: String) -> NSMenu {
            let menu = NSMenu(title: title)
            let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            parent.submenu = menu; main.addItem(parent)
            return menu
        }
        let app = submenu("影分快查")
        add(to: app, title: "设置…", selector: #selector(settings), key: ",")
        app.addItem(.separator())
        add(to: app, title: "退出影分快查", selector: #selector(quit), key: "q")
        let edit = submenu("编辑")
        for (title, selector, key) in [("撤销", Selector(("undo:")), "z"), ("重做", Selector(("redo:")), "Z"),
            ("剪切", #selector(NSText.cut(_:)), "x"), ("拷贝", #selector(NSText.copy(_:)), "c"),
            ("粘贴", #selector(NSText.paste(_:)), "v"), ("全选", #selector(NSText.selectAll(_:)), "a")] {
            edit.addItem(withTitle: title, action: selector, keyEquivalent: key)
        }
        let windows = submenu("窗口")
        windows.addItem(withTitle: "关闭", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windows.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApp.mainMenu = main
        NSApp.windowsMenu = windows
        applyIconPreference()
    }
    private func add(to menu: NSMenu, title: String, selector: Selector, key: String = "", enabled: Bool = true) {
        let item = menu.addItem(withTitle: title, action: selector, keyEquivalent: key)
        item.target = self; item.isEnabled = enabled
    }
    func applyIconPreference() {
        if Standby.showsIcon, statusItem == nil {
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = NSImage(systemSymbolName: "movieclapper", accessibilityDescription: "影分快查")
                ?? NSImage(systemSymbolName: "film", accessibilityDescription: "影分快查")
            item.button?.toolTip = "影分快查"
            item.button?.setAccessibilityLabel("影分快查")
            item.isVisible = true
            let menu = NSMenu(title: "影分快查")
            menu.autoenablesItems = false
            menu.delegate = self
            item.menu = menu
            statusItem = item
        } else if !Standby.showsIcon, let item = statusItem {
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
        log.info("Status item visible \(self.statusItem?.isVisible ?? false)")
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === statusItem?.menu else { return }
        let store = LookupStore.shared
        menu.removeAllItems()
        add(to: menu, title: "查询片名…", selector: #selector(query))
        add(to: menu, title: "上次评分", selector: #selector(last), enabled: store.hasLastResult)
        add(to: menu, title: "豆瓣详情", selector: #selector(details), enabled: store.hasDoubanLink)
        menu.addItem(.separator())
        add(to: menu, title: "设置…", selector: #selector(settings), key: ",")
        add(to: menu, title: "退出影分快查", selector: #selector(quit), key: "q")
    }
    @objc private func query() { GlobalHotKey.shared.showQuery() }
    @objc private func last() { LookupStore.shared.presentLastResult(details: false) }
    @objc private func details() { LookupStore.shared.presentLastResult(details: true) }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc func settings() {
        Standby.shared.setSettingsOpen(true)
        WindowRouter.shared.dismiss()
        if settingsWindow == nil {
            let area = NSScreen.main?.visibleFrame.size ?? NSSize(width: 570, height: 580)
            let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: min(550, area.width - 20), height: min(510, area.height - 70)),
                             styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            w.title = "影分快查设置"
            w.isReleasedWhenClosed = false
            w.isRestorable = false
            w.tabbingMode = .disallowed
            w.delegate = self
            w.contentView = NSHostingView(rootView: SettingsView())
            w.center()
            settingsWindow = w
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
    func windowWillClose(_ notification: Notification) {
        guard notification.object as? NSWindow === settingsWindow else { return }
        GlobalHotKey.shared.cancelRecording()
        settingsWindow?.delegate = nil
        settingsWindow?.contentView = nil
        settingsWindow = nil
        Standby.shared.setSettingsOpen(false)
    }
}
