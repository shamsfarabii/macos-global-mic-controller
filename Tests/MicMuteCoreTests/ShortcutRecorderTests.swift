import XCTest
import AppKit
import Carbon.HIToolbox
@testable import MicMuteCore

/// The recorder's decision logic — the safety-critical rule that a binding must
/// carry a modifier, plus cancel handling.
final class ShortcutRecorderTests: XCTestCase {

    func testPlainKey_isIgnored_notCaptured() {
        // A bare letter must never be captured — it would hijack normal typing.
        let r = ShortcutRecorder.interpret(keyCode: UInt16(kVK_ANSI_A), flags: [], chars: "a")
        XCTAssertEqual(r, .ignore)
    }

    func testEscapeWithoutModifiers_cancels() {
        let r = ShortcutRecorder.interpret(keyCode: UInt16(kVK_Escape), flags: [], chars: nil)
        XCTAssertEqual(r, .cancel)
    }

    func testEscapeWithModifier_isCapturable() {
        // ⌘⎋ is a legitimate binding, not a cancel.
        let r = ShortcutRecorder.interpret(keyCode: UInt16(kVK_Escape), flags: [.command], chars: nil)
        guard case .capture(let s) = r else { return XCTFail("expected capture, got \(r)") }
        XCTAssertEqual(s.display, "⌘⎋")
        XCTAssertEqual(s.carbonModifiers, UInt32(cmdKey))
    }

    func testSingleModifierPlusLetter_captures() {
        let r = ShortcutRecorder.interpret(keyCode: UInt16(kVK_ANSI_U), flags: [.command, .shift], chars: "u")
        guard case .capture(let s) = r else { return XCTFail("expected capture") }
        XCTAssertEqual(s.keyCode, UInt32(kVK_ANSI_U))
        XCTAssertEqual(s.carbonModifiers, UInt32(cmdKey | shiftKey))
        XCTAssertEqual(s.display, "⇧⌘U")
    }

    func testShiftOnlyModifier_isAccepted() {
        // Shift alone is still a modifier; Carbon accepts it.
        let r = ShortcutRecorder.interpret(keyCode: UInt16(kVK_ANSI_F), flags: [.shift], chars: "f")
        guard case .capture(let s) = r else { return XCTFail("expected capture") }
        XCTAssertEqual(s.carbonModifiers, UInt32(shiftKey))
    }

    func testCapsLockAloneDoesNotQualify() {
        // capsLock is not a hot-key modifier; treat as still-listening.
        let r = ShortcutRecorder.interpret(keyCode: UInt16(kVK_ANSI_G), flags: [.capsLock], chars: "g")
        XCTAssertEqual(r, .ignore)
    }
}
