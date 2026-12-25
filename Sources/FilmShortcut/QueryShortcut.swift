import AppKit
import Carbon

public struct QueryShortcut: Codable, Equatable {
    public var keyCode: UInt32?
    public var modifiers: UInt32
    public var keyName: String
    public static let standard = QueryShortcut(keyCode: nil, modifiers: UInt32(controlKey | optionKey), keyName: "")
    public var isModifierOnly: Bool { keyCode == nil }

    public var label: String {
        [(controlKey, "⌃"), (optionKey, "⌥"), (shiftKey, "⇧"), (cmdKey, "⌘")]
            .filter { modifiers & UInt32($0.0) != 0 }.map(\.1).joined() + keyName
    }
    public init(keyCode: UInt32?, modifiers: UInt32, keyName: String) {
        self.keyCode = keyCode; self.modifiers = modifiers; self.keyName = keyName
    }
    public init?(modifierOnly modifiers: UInt32) {
        let allowed = UInt32(controlKey | optionKey | cmdKey | shiftKey)
        guard modifiers & ~allowed == 0, modifiers.nonzeroBitCount >= 2,
              modifiers & UInt32(controlKey | cmdKey) != 0 else { return nil }
        self.init(keyCode: nil, modifiers: modifiers, keyName: "")
    }
    public init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        // Require Command or Control so a shortcut cannot intercept ordinary typing.
        guard flags.contains(.command) || flags.contains(.control) else { return nil }
        let modifiers = ModifierShortcutMonitor.carbonModifiers(flags)
        let special: [UInt16: String] = [49: "空格", 36: "↩", 48: "⇥", 51: "⌫", 117: "⌦", 123: "←", 124: "→", 125: "↓", 126: "↑", 115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"]
        let name = special[event.keyCode] ?? event.characters(byApplyingModifiers: [])?.uppercased() ?? ""
        guard !name.isEmpty, name.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) else { return nil }
        self.init(keyCode: UInt32(event.keyCode), modifiers: modifiers, keyName: name)
    }
}
