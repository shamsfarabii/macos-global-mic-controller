import XCTest
import AppKit
import Carbon.HIToolbox
@testable import MicMuteCore

/// Modifier translation, display strings, Codable round-trips, and action metadata.
final class ShortcutModelTests: XCTestCase {

    // MARK: carbonModifiers

    func testCarbonModifiers_singleFlags() {
        XCTAssertEqual(carbonModifiers(from: [.command]), UInt32(cmdKey))
        XCTAssertEqual(carbonModifiers(from: [.option]),  UInt32(optionKey))
        XCTAssertEqual(carbonModifiers(from: [.control]), UInt32(controlKey))
        XCTAssertEqual(carbonModifiers(from: [.shift]),   UInt32(shiftKey))
    }

    func testCarbonModifiers_combined() {
        let combo: NSEvent.ModifierFlags = [.command, .option, .control, .shift]
        XCTAssertEqual(carbonModifiers(from: combo),
                       UInt32(cmdKey | optionKey | controlKey | shiftKey))
    }

    func testCarbonModifiers_none() {
        XCTAssertEqual(carbonModifiers(from: []), 0)
    }

    func testCarbonModifiers_ignoresNonHotkeyFlags() {
        // capsLock / function must not contribute to the mask.
        XCTAssertEqual(carbonModifiers(from: [.capsLock, .function]), 0)
        XCTAssertEqual(carbonModifiers(from: [.command, .capsLock]), UInt32(cmdKey))
    }

    // MARK: shortcutDisplay

    func testDisplay_modifierOrderIsCanonical() {
        let all: NSEvent.ModifierFlags = [.command, .option, .control, .shift]
        let s = shortcutDisplay(flags: all, keyCode: UInt16(kVK_ANSI_M), chars: "m")
        XCTAssertEqual(s, "⌃⌥⇧⌘M")
    }

    func testDisplay_letterUppercased() {
        XCTAssertEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_ANSI_A), chars: "a"), "⌘A")
    }

    func testDisplay_specialKeysUseSymbols() {
        XCTAssertEqual(shortcutDisplay(flags: [.control], keyCode: UInt16(kVK_Space), chars: " "), "⌃Space")
        XCTAssertEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_Return), chars: "\r"), "⌘↩")
        XCTAssertEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_Escape), chars: nil), "⌘⎋")
        XCTAssertEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_LeftArrow), chars: nil), "⌘←")
    }

    func testDisplay_unknownKeyFallsBackToCode() {
        // No chars and not a known special key → "Key<code>".
        let s = shortcutDisplay(flags: [.command], keyCode: 999, chars: nil)
        XCTAssertEqual(s, "⌘Key999")
    }

    // MARK: Codable

    func testShortcut_codableRoundTrip() throws {
        let original = Shortcut(keyCode: 46, carbonModifiers: UInt32(cmdKey | shiftKey), display: "⌘⇧M")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Shortcut.self, from: data)
        XCTAssertEqual(decoded, original)
    }

    // MARK: HotKeyAction

    func testAction_idsAreUniqueAndNonZero() {
        let ids = HotKeyAction.allCases.map(\.hotKeyID)
        XCTAssertEqual(Set(ids).count, HotKeyAction.allCases.count, "hot-key ids must be distinct")
        XCTAssertFalse(ids.contains(0), "Carbon hot-key id 0 is reserved/invalid")
    }

    func testAction_storageKeysAreUnique() {
        let keys = HotKeyAction.allCases.map(\.storageKey)
        XCTAssertEqual(Set(keys).count, HotKeyAction.allCases.count)
    }

    func testAction_onlyToggleHasDefault() {
        XCTAssertNotNil(HotKeyAction.toggle.defaultShortcut)
        XCTAssertNil(HotKeyAction.mute.defaultShortcut)
        XCTAssertNil(HotKeyAction.unmute.defaultShortcut)
    }

    func testAction_toggleDefaultIsControlOptionCommandM() {
        let d = HotKeyAction.toggle.defaultShortcut
        XCTAssertEqual(d?.keyCode, UInt32(kVK_ANSI_M))
        XCTAssertEqual(d?.carbonModifiers, UInt32(controlKey | optionKey | cmdKey))
        XCTAssertEqual(d?.display, "⌃⌥⌘M")
    }
}
