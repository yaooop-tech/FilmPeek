import AppKit
import Carbon
import Combine
import OSLog
import FilmShortcut

/// Ordinary combinations use Carbon; modifier-only gestures use a passive modifier observer.
@MainActor final class GlobalHotKey: ObservableObject {
    static let shared = GlobalHotKey()
    @Published private(set) var shortcut: QueryShortcut
    @Published private(set) var isEnabled: Bool
    @Published private(set) var isRecording = false
    @Published private(set) var recordingLabel = ""
    @Published private(set) var needsModifierPermission = false
    @Published private(set) var message = ""
    private let listener = ShortcutListener()
    private var started = false
    var isListening: Bool { listener.isListening }
    private var modifierRecorder = ModifierChordRecorder()
    private var recordingHadKey = false
    private var pendingShortcut: QueryShortcut?
    private var recorder: Any?
    private var windowObserver: NSObjectProtocol?
    private weak var recordingWindow: NSWindow?
    private let logger = Logger(subsystem: "com.yaooop.FilmPeek", category: "Shortcut")
    private let defaults = UserDefaults.standard

    private init() {
        let data = UserDefaults.standard.data(forKey: "queryShortcut.v1")
        // One-time requested change from the previous default to Control + Option.
        let replaceDefault = !UserDefaults.standard.bool(forKey: "queryShortcut.modifierDefault.v1")
        shortcut = replaceDefault ? .standard : data.flatMap { try? JSONDecoder().decode(QueryShortcut.self, from: $0) } ?? .standard
        isEnabled = UserDefaults.standard.object(forKey: "queryShortcut.enabled") as? Bool ?? true
        if replaceDefault {
            if let data { defaults.set(data, forKey: "queryShortcut.beforeModifierDefault") }
            defaults.set(try? JSONEncoder().encode(shortcut), forKey: "queryShortcut.v1")
            defaults.set(true, forKey: "queryShortcut.modifierDefault.v1")
        }
    }
    func start() {
        guard !started else { return }
        started = true
        if isEnabled { registerCurrent() }
        let center = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(resume), name: event, object: nil)
        }
    }
    @objc private func resume() {
        guard isEnabled, !isRecording, !Standby.shared.handingOff else { return }
        if !listener.resetAfterWake() { registerCurrent() }
    }
    func yieldToStandby() { unregister() }
    func resumeForeground() {
        if isEnabled && !isRecording && !listener.isListening { registerCurrent() }
    }
    func showQuery() {
        guard !isRecording else { return }
        Standby.shared.activateUI()
        LookupStore.shared.reset()
        WindowRouter.shared.present(nearPointer: false)
        logger.info("Query opened from shortcut or menu")
    }
    func setEnabled(_ value: Bool) {
        cancelRecording()
        unregister()
        isEnabled = value
        defaults.set(value, forKey: "queryShortcut.enabled")
        message = ""
        if !value { needsModifierPermission = false; pendingShortcut = nil }
        if value { registerCurrent() }
    }
    private func register(_ value: QueryShortcut) -> OSStatus {
        let status = listener.register(value, localEvents: true) { [weak self] in self?.showQuery() }
        needsModifierPermission = value.isModifierOnly && status != noErr
        return status
    }
    private func registerCurrent() {
        let status = register(shortcut)
        if status == noErr { message = "" }
        else { message = needsModifierPermission ? "系统尚未允许检测全局修饰键，可在输入监控设置中启用。" : "这个组合无法启用，可能已被占用。请换一个快捷键。" }
        logger.info("Global shortcut registration status \(status)")
    }
    private func unregister() { listener.stop() }
    func beginRecording() {
        guard !isRecording, let window = NSApp.keyWindow else { return }
        unregister()
        modifierRecorder = ModifierChordRecorder(); recordingHadKey = false; recordingLabel = ""
        recordingWindow = window; isRecording = true; message = "按下组合再松开。支持仅 ⌃⌥ 等两个修饰键；Esc 取消。"
        recorder = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            let consumed = MainActor.assumeIsolated {
                guard let self, self.isRecording, NSApp.keyWindow === self.recordingWindow else { return false }
                if event.type == .flagsChanged {
                    self.recordModifiers(event.modifierFlags)
                    return true
                }
                guard !event.isARepeat else { return true }
                if event.keyCode == UInt16(kVK_Escape) { self.cancelRecording(); return true }
                self.recordingHadKey = true
                guard let shortcut = QueryShortcut(event: event) else { self.message = "请使用包含 ⌃ 或 ⌘ 的组合键。"; return true }
                self.save(shortcut)
                return true
            }
            return consumed ? nil : event
        }
        windowObserver = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.cancelRecording() }
        }
    }
    private func recordModifiers(_ flags: NSEvent.ModifierFlags) {
        let modifiers = ModifierShortcutMonitor.carbonModifiers(flags)
        recordingLabel = QueryShortcut(keyCode: nil, modifiers: modifiers, keyName: "").label
        let recorded = modifierRecorder.update(modifiers: modifiers)
        if modifiers == 0 {
            defer { recordingHadKey = false }
            if !recordingHadKey, let recorded, let value = QueryShortcut(modifierOnly: recorded) { save(value) }
            else if !recordingHadKey { message = "仅修饰键时，请同时按下至少两个，包含 ⌃ 或 ⌘，再全部松开。" }
        }
    }
    private func endRecording() {
        if let recorder { NSEvent.removeMonitor(recorder) }; recorder = nil
        if let windowObserver { NotificationCenter.default.removeObserver(windowObserver) }; windowObserver = nil
        recordingWindow = nil; isRecording = false; recordingLabel = ""
        modifierRecorder = ModifierChordRecorder(); recordingHadKey = false
    }
    func cancelRecording() {
        guard isRecording else { return }
        endRecording(); message = ""
        if isEnabled { registerCurrent() }
    }
    func restoreDefault() { save(.standard) }
    func requestModifierPermission() {
        _ = CGRequestListenEventAccess()
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")!)
    }
    func retryRegistration() {
        guard isEnabled, !isRecording, needsModifierPermission else { return }
        if let pendingShortcut { save(pendingShortcut); return }
        unregister(); message = ""; registerCurrent()
    }
    private func save(_ value: QueryShortcut) {
        pendingShortcut = nil
        endRecording(); unregister()
        let status = register(value)
        guard status == noErr else {
            let permissionMissing = needsModifierPermission
            if isEnabled { registerCurrent() }
            message = permissionMissing ? "系统尚未允许检测全局修饰键。原快捷键已保留。" : "这个组合无法启用，可能已被占用。原快捷键已保留。"
            needsModifierPermission = permissionMissing
            if permissionMissing { pendingShortcut = value }
            return
        }
        shortcut = value
        defaults.set(try? JSONEncoder().encode(value), forKey: "queryShortcut.v1")
        if !isEnabled { unregister() }
        message = "已保存"
        logger.info("Custom shortcut saved")
    }
}
