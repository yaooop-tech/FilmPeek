import Foundation

/// A modifier gesture fires once, on full release, only if no other input occurred.
/// The input counter is aggregate activity; no typed key or text is needed.
public struct ModifierChord: Sendable {
    public let target: UInt32
    private var active = false
    private var reachedTarget = false
    private var blocked = false
    private var initialActivity: UInt64 = 0

    public init(target: UInt32, ignoreCurrentGesture: Bool = false) {
        self.target = target
        active = ignoreCurrentGesture; blocked = ignoreCurrentGesture
    }
    public mutating func update(modifiers: UInt32, activity: UInt64) -> Bool {
        if !active, modifiers != 0 {
            active = true; initialActivity = activity
        }
        guard active else { return false }
        if activity != initialActivity || modifiers & ~target != 0 { blocked = true }
        if modifiers == target { reachedTarget = true }
        guard modifiers == 0 else { return false }
        let shouldFire = reachedTarget && !blocked && target.nonzeroBitCount >= 2
        self = ModifierChord(target: target)
        return shouldFire
    }
}

/// Records the largest simultaneous modifier chord, committing only on full release.
public struct ModifierChordRecorder: Sendable {
    private var seen: UInt32 = 0
    private var peak: UInt32 = 0
    public init() {}
    public mutating func update(modifiers: UInt32) -> UInt32? {
        guard modifiers != 0 else {
            let result = peak.nonzeroBitCount >= 2 && seen == peak ? peak : nil
            self = ModifierChordRecorder()
            return result
        }
        seen |= modifiers
        if modifiers.nonzeroBitCount > peak.nonzeroBitCount { peak = modifiers }
        return nil
    }
}
