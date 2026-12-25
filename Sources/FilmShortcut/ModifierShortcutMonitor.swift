import AppKit
import Carbon
import OSLog

/// Passively observes modifier changes only. No key-down/up contents are requested.
@MainActor public final class ModifierShortcutMonitor {
    public init() {}
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var localMonitor: Any?
    private var chord = ModifierChord(target: 0)
    private var onTrigger: (() -> Void)?
    private let logger = Logger(subsystem: "com.yaooop.FilmPeek", category: "ModifierShortcut")

    public func start(modifiers: UInt32, localEvents: Bool = true, onTrigger: @escaping () -> Void) -> Bool {
        stop()
        resetGesture(target: modifiers)
        self.onTrigger = onTrigger
        // flagsChanged is deliberately the only event type in this passive tap.
        let mask = CGEventMask(1) << CGEventType.flagsChanged.rawValue
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .tailAppendEventTap, options: .listenOnly,
                                         eventsOfInterest: mask, callback: { _, type, event, context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let owner = Unmanaged<ModifierShortcutMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    owner.resetGesture(target: owner.chord.target)
                    if let tap = owner.tap { CGEvent.tapEnable(tap: tap, enable: true) }
                } else if type == .flagsChanged {
                    owner.consume(ModifierShortcutMonitor.carbonModifiers(NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue))))
                }
            }
            return Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            logger.info("Modifier-only observer unavailable")
            self.onTrigger = nil
            return false
        }
        self.tap = tap
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else { stop(); return false }
        self.source = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        // Also cover events explicitly routed to this app by native accessibility tools.
        if localEvents {
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
                MainActor.assumeIsolated { self?.consume(Self.carbonModifiers(event.modifierFlags)) }
                return event
            }
        }
        guard isListening else { stop(); return false }
        logger.info("Modifier-only observer enabled")
        return true
    }
    public var isListening: Bool {
        guard let tap, let source else { return false }
        return CFMachPortIsValid(tap) && CFRunLoopSourceIsValid(source) && CGEvent.tapIsEnabled(tap: tap)
    }
    private func resetGesture(target: UInt32) {
        let flags = CGEventSource.flagsState(.combinedSessionState)
        chord = ModifierChord(target: target, ignoreCurrentGesture: Self.carbonModifiers(NSEvent.ModifierFlags(rawValue: UInt(flags.rawValue))) != 0)
    }
    public func resumeAfterWake() -> Bool {
        resetGesture(target: chord.target)
        if let tap, CFMachPortIsValid(tap), !CGEvent.tapIsEnabled(tap: tap) { CGEvent.tapEnable(tap: tap, enable: true) }
        return isListening
    }
    public func stop() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false); CFMachPortInvalidate(tap) }
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        tap = nil; source = nil; localMonitor = nil; onTrigger = nil
        chord = ModifierChord(target: 0)
    }
    private func consume(_ modifiers: UInt32) {
        // Aggregate activity counts distinguish a modifier tap from Ctrl-Option-F or a modified click.
        // They contain neither key identities nor text and are never stored or logged.
        let activity = [CGEventType.keyDown, .keyUp, .leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp, .otherMouseDown, .otherMouseUp, .scrollWheel]
            .reduce(UInt64(0)) { $0 + UInt64(CGEventSource.counterForEventType(.combinedSessionState, eventType: $1)) }
        if chord.update(modifiers: modifiers, activity: activity) {
            logger.info("Modifier-only shortcut triggered")
            Task { @MainActor [weak self] in self?.onTrigger?() }
        }
    }
    nonisolated public static func carbonModifiers(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        var modifiers: UInt32 = 0
        for (flag, carbon): (NSEvent.ModifierFlags, Int) in [(.command, cmdKey), (.control, controlKey), (.option, optionKey), (.shift, shiftKey)] {
            if flags.contains(flag) { modifiers |= UInt32(carbon) }
        }
        return modifiers
    }
}
