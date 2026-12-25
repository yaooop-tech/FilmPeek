import AppKit
import Carbon

/// One registration at a time. The foreground app and the sleeping utility use the same logic.
@MainActor public final class ShortcutListener {
    private let modifiers = ModifierShortcutMonitor()
    private var carbonKey: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var action: (() -> Void)?
    public private(set) var active: QueryShortcut?
    public init() {}

    public var isListening: Bool {
        guard let active else { return false }
        return active.isModifierOnly ? modifiers.isListening : carbonKey != nil && handler != nil
    }

    public func register(_ value: QueryShortcut, localEvents: Bool, action: @escaping () -> Void) -> OSStatus {
        stop()
        if value.isModifierOnly {
            guard QueryShortcut(modifierOnly: value.modifiers) != nil,
                  modifiers.start(modifiers: value.modifiers, localEvents: localEvents, onTrigger: action) else {
                return OSStatus(eventInternalErr)
            }
        } else {
            guard let keyCode = value.keyCode else { return OSStatus(paramErr) }
            var symbolic: Unmanaged<CFArray>?
            if CopySymbolicHotKeys(&symbolic) == noErr,
               let shortcuts = symbolic?.takeRetainedValue() as? [[String: Any]],
               shortcuts.contains(where: {
                   ($0[kHISymbolicHotKeyEnabled as String] as? Bool) == true &&
                   ($0[kHISymbolicHotKeyCode as String] as? NSNumber)?.uint32Value == keyCode &&
                   ($0[kHISymbolicHotKeyModifiers as String] as? NSNumber)?.uint32Value == value.modifiers
               }) { return OSStatus(eventHotKeyExistsErr) }
            var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            let status = InstallEventHandler(GetEventDispatcherTarget(), { _, event, context in
                var id = EventHotKeyID()
                guard let event, let context,
                      GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                        nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                      id.signature == 0x46504B31, id.id == 1 else { return OSStatus(eventNotHandledErr) }
                MainActor.assumeIsolated { Unmanaged<ShortcutListener>.fromOpaque(context).takeUnretainedValue().action?() }
                return noErr
            }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
            guard status == noErr else { return status }
            let result = RegisterEventHotKey(keyCode, value.modifiers, EventHotKeyID(signature: 0x46504B31, id: 1),
                                             GetEventDispatcherTarget(), OptionBits(kEventHotKeyExclusive), &carbonKey)
            guard result == noErr else { stop(); return result }
        }
        self.action = action
        active = value
        return noErr
    }
    public func resetAfterWake() -> Bool {
        guard let active else { return false }
        return active.isModifierOnly ? modifiers.resumeAfterWake() : isListening
    }
    public func stop() {
        modifiers.stop()
        if let carbonKey { UnregisterEventHotKey(carbonKey) }
        if let handler { RemoveEventHandler(handler) }
        carbonKey = nil; handler = nil; action = nil; active = nil
    }
}
