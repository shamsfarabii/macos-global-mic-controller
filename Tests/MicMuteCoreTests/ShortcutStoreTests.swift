import XCTest
import Carbon.HIToolbox
@testable import MicMuteCore

/// Persistence semantics: default vs. custom vs. explicitly-cleared, isolated in
/// a throwaway UserDefaults suite so the real app defaults are never touched.
final class ShortcutStoreTests: XCTestCase {
    private let suiteName = AppInfo.testSuiteName
    private var suite: UserDefaults!

    override func setUp() {
        super.setUp()
        suite = UserDefaults(suiteName: suiteName)
        suite.removePersistentDomain(forName: suiteName)
        ShortcutStore.defaults = suite
    }

    override func tearDown() {
        suite.removePersistentDomain(forName: suiteName)
        ShortcutStore.defaults = .standard
        super.tearDown()
    }

    func testUnset_toggleReturnsDefault() {
        XCTAssertEqual(ShortcutStore.load(.toggle), HotKeyAction.toggle.defaultShortcut)
    }

    func testUnset_muteAndUnmuteReturnNil() {
        XCTAssertNil(ShortcutStore.load(.mute))
        XCTAssertNil(ShortcutStore.load(.unmute))
    }

    func testSaveThenLoad_returnsSavedValue() {
        let custom = Shortcut(keyCode: UInt32(kVK_ANSI_U),
                              carbonModifiers: UInt32(cmdKey | shiftKey), display: "⇧⌘U")
        ShortcutStore.save(custom, for: .unmute)
        XCTAssertEqual(ShortcutStore.load(.unmute), custom)
    }

    func testClear_returnsNilEvenForToggle() {
        // Clearing must override the built-in default and persist as "off".
        ShortcutStore.clear(.toggle)
        XCTAssertNil(ShortcutStore.load(.toggle))
    }

    func testReset_restoresDefaultForToggle() {
        ShortcutStore.save(Shortcut(keyCode: 1, carbonModifiers: UInt32(cmdKey), display: "⌘S"), for: .toggle)
        ShortcutStore.reset(.toggle)
        XCTAssertEqual(ShortcutStore.load(.toggle), HotKeyAction.toggle.defaultShortcut)
    }

    func testReset_restoresNilForMute() {
        ShortcutStore.save(Shortcut(keyCode: 1, carbonModifiers: UInt32(cmdKey), display: "⌘S"), for: .mute)
        ShortcutStore.reset(.mute)
        XCTAssertNil(ShortcutStore.load(.mute))
    }

    func testActionsAreIndependent() {
        let a = Shortcut(keyCode: 1, carbonModifiers: UInt32(cmdKey), display: "⌘A")
        let b = Shortcut(keyCode: 2, carbonModifiers: UInt32(optionKey), display: "⌥B")
        ShortcutStore.save(a, for: .mute)
        ShortcutStore.save(b, for: .unmute)
        XCTAssertEqual(ShortcutStore.load(.mute), a)
        XCTAssertEqual(ShortcutStore.load(.unmute), b)
        XCTAssertEqual(ShortcutStore.load(.toggle), HotKeyAction.toggle.defaultShortcut) // untouched
    }

    func testClearedThenSaved_reactivates() {
        ShortcutStore.clear(.toggle)
        XCTAssertNil(ShortcutStore.load(.toggle))
        let s = Shortcut(keyCode: 4, carbonModifiers: UInt32(cmdKey), display: "⌘Z")
        ShortcutStore.save(s, for: .toggle)
        XCTAssertEqual(ShortcutStore.load(.toggle), s)
    }
}
