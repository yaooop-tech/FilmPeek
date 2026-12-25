import XCTest
@testable import FilmShortcut

final class ModifierChordTests: XCTestCase {
    private let control: UInt32 = 1
    private let option: UInt32 = 2
    private let shift: UInt32 = 4

    func testExistingShortcutSurvivesWindowlessRelaunch() throws {
        let stored = Data(#"{"keyName":"","modifiers":6144}"#.utf8)
        let value = try JSONDecoder().decode(QueryShortcut.self, from: stored)
        XCTAssertEqual(value, .standard)
        XCTAssertEqual(value.label, "⌃⌥")
        var chord = ModifierChord(target: value.modifiers)
        let sequence: [UInt32] = [4096, 6144, 2048, 0, 0]
        XCTAssertEqual(sequence.map { chord.update(modifiers: $0, activity: 42) }, [false, false, false, true, false])
    }

    func testCustomShortcutSurvivesWindowlessRelaunch() throws {
        for value in [QueryShortcut(keyCode: 40, modifiers: 6144, keyName: "K"), try XCTUnwrap(QueryShortcut(modifierOnly: 2304))] {
            let saved = try JSONEncoder().encode(value)
            XCTAssertEqual(try JSONDecoder().decode(QueryShortcut.self, from: saved), value)
        }
    }

    func testBothPressOrdersFireOnlyAfterAllKeysAreReleased() {
        for sequence: [UInt32] in [[1, 3, 2, 0], [2, 3, 1, 0], [3, 0]] {
            var chord = ModifierChord(target: control | option)
            let results = sequence.map { chord.update(modifiers: $0, activity: 7) }
            XCTAssertEqual(results, Array(repeating: false, count: sequence.count - 1) + [true])
            XCTAssertFalse(chord.update(modifiers: 0, activity: 7))
        }
    }
    func testLetterOrMouseActivityCancelsLargerShortcut() {
        var chord = ModifierChord(target: control | option)
        XCTAssertFalse(chord.update(modifiers: control, activity: 10))
        XCTAssertFalse(chord.update(modifiers: control | option, activity: 10))
        XCTAssertFalse(chord.update(modifiers: option, activity: 11))
        XCTAssertFalse(chord.update(modifiers: 0, activity: 11))
        XCTAssertFalse(chord.update(modifiers: control | option, activity: 11))
        XCTAssertTrue(chord.update(modifiers: 0, activity: 11))
    }
    func testExtraModifierAndUnrelatedGestureDoNotTrigger() {
        for sequence: [UInt32] in [[1, 0, 2, 0], [4, 7, 3, 0], [1, 3, 7, 0], [3, 7, 3, 0]] {
            var chord = ModifierChord(target: control | option)
            XCTAssertFalse(sequence.contains { chord.update(modifiers: $0, activity: 0) })
        }
    }
    func testRegistrationWhileHeldDoesNotImmediatelyTrigger() {
        var chord = ModifierChord(target: control | option, ignoreCurrentGesture: true)
        XCTAssertFalse(chord.update(modifiers: 3, activity: 0))
        XCTAssertFalse(chord.update(modifiers: 0, activity: 0))
        XCTAssertFalse(chord.update(modifiers: 3, activity: 0))
        XCTAssertTrue(chord.update(modifiers: 0, activity: 0))
    }
    func testRecorderAcceptsModifierOnlyAndThreeKeyChords() {
        for sequence: [UInt32] in [[1, 3, 1, 0], [2, 3, 2, 0], [1, 3, 7, 3, 1, 0]] {
            var recorder = ModifierChordRecorder()
            let results = sequence.compactMap { recorder.update(modifiers: $0) }
            XCTAssertEqual(results, [sequence.max()!])
        }
    }
    func testRecorderRejectsSingleOrNonSimultaneousModifiers() {
        for sequence: [UInt32] in [[1, 0], [1, 0, 2, 0], [1, 3, 2, 6, 0]] {
            var recorder = ModifierChordRecorder()
            XCTAssertTrue(sequence.compactMap { recorder.update(modifiers: $0) }.isEmpty)
        }
    }
}
