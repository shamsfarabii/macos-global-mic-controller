import Foundation
import AppKit
import Carbon.HIToolbox
import MicMuteCore

// MARK: - Tiny test harness (no XCTest, so it runs with Command Line Tools only)

final class Runner {
    var passed = 0, failed = 0, skipped = 0
    private var current = ""

    func suite(_ name: String, _ body: () -> Void) {
        print("\n\u{001B}[1m▸ \(name)\u{001B}[0m")
        body()
    }

    func test(_ name: String, _ body: () throws -> Void) {
        current = name
        do {
            try body()
            passed += 1
            print("  \u{001B}[32m✓\u{001B}[0m \(name)")
        } catch let e as Skip {
            skipped += 1
            print("  \u{001B}[33m∼\u{001B}[0m \(name) — SKIPPED: \(e.reason)")
        } catch let e as Fail {
            failed += 1
            print("  \u{001B}[31m✗\u{001B}[0m \(name)\n      \(e.message)")
        } catch {
            failed += 1
            print("  \u{001B}[31m✗\u{001B}[0m \(name)\n      unexpected error: \(error)")
        }
    }

    func summary() -> Int32 {
        print("\n\u{001B}[1m──────────────────────────────────────────\u{001B}[0m")
        let status = failed == 0 ? "\u{001B}[32mPASS\u{001B}[0m" : "\u{001B}[31mFAIL\u{001B}[0m"
        print("\(status)  \(passed) passed, \(failed) failed, \(skipped) skipped")
        return failed == 0 ? 0 : 1
    }
}

struct Fail: Error { let message: String }
struct Skip: Error { let reason: String }

func expect(_ cond: Bool, _ msg: @autoclosure () -> String) throws {
    if !cond { throw Fail(message: msg()) }
}
func expectEqual<T: Equatable>(_ a: T, _ b: T, _ label: String = "") throws {
    if a != b { throw Fail(message: "\(label) expected \(b), got \(a)") }
}
func skipUnless(_ cond: Bool, _ reason: String) throws {
    if !cond { throw Skip(reason: reason) }
}
func settle() { RunLoop.current.run(until: Date().addingTimeInterval(0.05)) }

let r = Runner()

// MARK: - Shortcut model & helpers

r.suite("Modifier translation & display") {
    r.test("single modifier flags map to Carbon bits") {
        try expectEqual(carbonModifiers(from: [.command]), UInt32(cmdKey), "command")
        try expectEqual(carbonModifiers(from: [.option]),  UInt32(optionKey), "option")
        try expectEqual(carbonModifiers(from: [.control]), UInt32(controlKey), "control")
        try expectEqual(carbonModifiers(from: [.shift]),   UInt32(shiftKey), "shift")
    }
    r.test("combined modifiers OR together") {
        try expectEqual(carbonModifiers(from: [.command, .option, .control, .shift]),
                        UInt32(cmdKey | optionKey | controlKey | shiftKey))
    }
    r.test("no modifiers → 0") {
        try expectEqual(carbonModifiers(from: []), 0)
    }
    r.test("capsLock/function are ignored") {
        try expectEqual(carbonModifiers(from: [.capsLock, .function]), 0)
        try expectEqual(carbonModifiers(from: [.command, .capsLock]), UInt32(cmdKey))
    }
    r.test("display uses canonical ⌃⌥⇧⌘ order") {
        try expectEqual(shortcutDisplay(flags: [.command, .option, .control, .shift],
                                        keyCode: UInt16(kVK_ANSI_M), chars: "m"), "⌃⌥⇧⌘M")
    }
    r.test("letters are uppercased") {
        try expectEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_ANSI_A), chars: "a"), "⌘A")
    }
    r.test("special keys use symbols") {
        try expectEqual(shortcutDisplay(flags: [.control], keyCode: UInt16(kVK_Space), chars: " "), "⌃Space")
        try expectEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_Return), chars: "\r"), "⌘↩")
        try expectEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_Escape), chars: nil), "⌘⎋")
        try expectEqual(shortcutDisplay(flags: [.command], keyCode: UInt16(kVK_LeftArrow), chars: nil), "⌘←")
    }
    r.test("unknown key falls back to Key<code>") {
        try expectEqual(shortcutDisplay(flags: [.command], keyCode: 999, chars: nil), "⌘Key999")
    }
}

r.suite("Shortcut Codable & HotKeyAction metadata") {
    r.test("Shortcut round-trips through JSON") {
        let original = Shortcut(keyCode: 46, carbonModifiers: UInt32(cmdKey | shiftKey), display: "⌘⇧M")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Shortcut.self, from: data)
        try expectEqual(decoded, original)
    }
    r.test("hot-key ids are unique and non-zero") {
        let ids = HotKeyAction.allCases.map(\.hotKeyID)
        try expect(Set(ids).count == ids.count, "ids not unique: \(ids)")
        try expect(!ids.contains(0), "id 0 is reserved/invalid")
    }
    r.test("storage keys are unique") {
        let keys = HotKeyAction.allCases.map(\.storageKey)
        try expect(Set(keys).count == keys.count, "keys not unique: \(keys)")
    }
    r.test("only Toggle ships a default binding") {
        try expect(HotKeyAction.toggle.defaultShortcut != nil, "toggle should have a default")
        try expect(HotKeyAction.mute.defaultShortcut == nil, "mute should be unset")
        try expect(HotKeyAction.unmute.defaultShortcut == nil, "unmute should be unset")
    }
    r.test("Toggle default is ⌃⌥⌘M") {
        let d = HotKeyAction.toggle.defaultShortcut
        try expectEqual(d?.keyCode, UInt32(kVK_ANSI_M))
        try expectEqual(d?.carbonModifiers, UInt32(controlKey | optionKey | cmdKey))
        try expectEqual(d?.display, "⌃⌥⌘M")
    }
}

// MARK: - Recorder (safety-critical: must require a modifier)

r.suite("Shortcut recorder rules") {
    r.test("a plain key is ignored, never captured") {
        try expectEqual(ShortcutRecorder.interpret(keyCode: UInt16(kVK_ANSI_A), flags: [], chars: "a"),
                        .ignore)
    }
    r.test("Escape without modifiers cancels") {
        try expectEqual(ShortcutRecorder.interpret(keyCode: UInt16(kVK_Escape), flags: [], chars: nil),
                        .cancel)
    }
    r.test("Escape WITH a modifier is a valid binding") {
        guard case .capture(let s) = ShortcutRecorder.interpret(
            keyCode: UInt16(kVK_Escape), flags: [.command], chars: nil) else {
            throw Fail(message: "expected capture")
        }
        try expectEqual(s.display, "⌘⎋")
    }
    r.test("modifier + letter captures with correct fields") {
        guard case .capture(let s) = ShortcutRecorder.interpret(
            keyCode: UInt16(kVK_ANSI_U), flags: [.command, .shift], chars: "u") else {
            throw Fail(message: "expected capture")
        }
        try expectEqual(s.keyCode, UInt32(kVK_ANSI_U))
        try expectEqual(s.carbonModifiers, UInt32(cmdKey | shiftKey))
        try expectEqual(s.display, "⇧⌘U")
    }
    r.test("shift-only is accepted") {
        guard case .capture(let s) = ShortcutRecorder.interpret(
            keyCode: UInt16(kVK_ANSI_F), flags: [.shift], chars: "f") else {
            throw Fail(message: "expected capture")
        }
        try expectEqual(s.carbonModifiers, UInt32(shiftKey))
    }
    r.test("capsLock alone does not qualify as a modifier") {
        try expectEqual(ShortcutRecorder.interpret(keyCode: UInt16(kVK_ANSI_G), flags: [.capsLock], chars: "g"),
                        .ignore)
    }
}

// MARK: - Persistence (isolated defaults suite)

r.suite("ShortcutStore persistence") {
    let suiteName = AppInfo.harnessSuiteName
    let suite = UserDefaults(suiteName: suiteName)!
    func reset() { suite.removePersistentDomain(forName: suiteName); ShortcutStore.defaults = suite }

    r.test("unset Toggle returns the default") {
        reset()
        try expectEqual(ShortcutStore.load(.toggle), HotKeyAction.toggle.defaultShortcut)
    }
    r.test("unset Mute/Unmute return nil") {
        reset()
        try expect(ShortcutStore.load(.mute) == nil, "mute should be nil")
        try expect(ShortcutStore.load(.unmute) == nil, "unmute should be nil")
    }
    r.test("save then load returns the saved value") {
        reset()
        let custom = Shortcut(keyCode: UInt32(kVK_ANSI_U), carbonModifiers: UInt32(cmdKey | shiftKey), display: "⇧⌘U")
        ShortcutStore.save(custom, for: .unmute)
        try expectEqual(ShortcutStore.load(.unmute), custom)
    }
    r.test("clear returns nil even for Toggle (overrides default)") {
        reset()
        ShortcutStore.clear(.toggle)
        try expect(ShortcutStore.load(.toggle) == nil, "cleared toggle should be nil")
    }
    r.test("reset restores default for Toggle") {
        reset()
        ShortcutStore.save(Shortcut(keyCode: 1, carbonModifiers: UInt32(cmdKey), display: "⌘S"), for: .toggle)
        ShortcutStore.reset(.toggle)
        try expectEqual(ShortcutStore.load(.toggle), HotKeyAction.toggle.defaultShortcut)
    }
    r.test("reset restores nil for Mute") {
        reset()
        ShortcutStore.save(Shortcut(keyCode: 1, carbonModifiers: UInt32(cmdKey), display: "⌘S"), for: .mute)
        ShortcutStore.reset(.mute)
        try expect(ShortcutStore.load(.mute) == nil, "reset mute should be nil")
    }
    r.test("actions persist independently") {
        reset()
        let a = Shortcut(keyCode: 1, carbonModifiers: UInt32(cmdKey), display: "⌘A")
        let b = Shortcut(keyCode: 2, carbonModifiers: UInt32(optionKey), display: "⌥B")
        ShortcutStore.save(a, for: .mute)
        ShortcutStore.save(b, for: .unmute)
        try expectEqual(ShortcutStore.load(.mute), a)
        try expectEqual(ShortcutStore.load(.unmute), b)
        try expectEqual(ShortcutStore.load(.toggle), HotKeyAction.toggle.defaultShortcut)
    }
    r.test("cleared then saved reactivates") {
        reset()
        ShortcutStore.clear(.toggle)
        try expect(ShortcutStore.load(.toggle) == nil, "should be cleared")
        let s = Shortcut(keyCode: 4, carbonModifiers: UInt32(cmdKey), display: "⌘Z")
        ShortcutStore.save(s, for: .toggle)
        try expectEqual(ShortcutStore.load(.toggle), s)
    }

    // cleanup
    suite.removePersistentDomain(forName: suiteName)
    ShortcutStore.defaults = .standard
}

// MARK: - Hot-key routing (the cross-fire regression)

r.suite("Hot-key dispatch routing") {
    r.test("a press fires ONLY its own handler (no cross-firing)") {
        let router = HotKeyRouter()
        var fired: [String] = []
        router.set(1) { fired.append("toggle") }
        router.set(2) { fired.append("mute") }
        router.set(3) { fired.append("unmute") }
        router.dispatch(2)
        try expectEqual(fired, ["mute"])
        router.dispatch(3)
        try expectEqual(fired, ["mute", "unmute"])
    }
    r.test("unknown id is a no-op") {
        let router = HotKeyRouter()
        var count = 0
        router.set(1) { count += 1 }
        router.dispatch(99)
        try expectEqual(count, 0)
    }
    r.test("re-setting an id replaces the handler, no duplicate") {
        let router = HotKeyRouter()
        var value = 0
        router.set(1) { value = 10 }
        router.set(1) { value = 20 }
        router.dispatch(1)
        try expectEqual(value, 20)
        try expectEqual(router.registeredIDs, Set<UInt32>([1]))
    }
    r.test("remove stops dispatch") {
        let router = HotKeyRouter()
        var count = 0
        router.set(1) { count += 1 }
        router.remove(1)
        router.dispatch(1)
        try expectEqual(count, 0)
        try expect(router.registeredIDs.isEmpty, "should be empty")
    }
    r.test("real Carbon registration routes to its handler") {
        let center = HotKeyCenter()
        var fired = false
        let ok = center.register(id: 42, keyCode: UInt32(kVK_F19),
                                 modifiers: UInt32(controlKey | optionKey | cmdKey)) { fired = true }
        try skipUnless(ok, "Carbon hot-key registration unavailable here")
        try expect(center.router.registeredIDs.contains(42), "id 42 should be registered")
        center.router.dispatch(42)
        try expect(fired, "handler should be reachable")
        center.unregister(id: 42)
        try expect(!center.router.registeredIDs.contains(42), "should be unregistered")
    }
    r.test("re-registering same id replaces cleanly") {
        let center = HotKeyCenter()
        let ok1 = center.register(id: 7, keyCode: UInt32(kVK_F18), modifiers: UInt32(controlKey | optionKey)) {}
        try skipUnless(ok1, "Carbon hot-key registration unavailable here")
        let ok2 = center.register(id: 7, keyCode: UInt32(kVK_F17), modifiers: UInt32(controlKey | optionKey)) {}
        try expect(ok2, "re-register should succeed")
        try expectEqual(center.router.registeredIDs.filter { $0 == 7 }.count, 1)
        center.unregister(id: 7)
    }
}

// MARK: - CoreAudio mute (real device; state is snapshotted and restored)

r.suite("MicController on the real input device") {
    let mic = MicController()
    let controllable = mic.isControllable
    let original = mic.isMuted

    r.test("device is controllable") {
        try skipUnless(controllable, "no controllable default input device")
    }
    r.test("setMuted(true) reports muted") {
        try skipUnless(controllable, "no controllable input device")
        mic.setMuted(true); settle()
        try expect(mic.isMuted, "should be muted after setMuted(true)")
    }
    r.test("setMuted(false) reports live") {
        try skipUnless(controllable, "no controllable input device")
        mic.setMuted(true); settle()
        mic.setMuted(false); settle()
        try expect(!mic.isMuted, "should be live after setMuted(false)")
    }
    r.test("toggle flips state both ways") {
        try skipUnless(controllable, "no controllable input device")
        mic.setMuted(false); settle()
        mic.toggle(); settle()
        try expect(mic.isMuted, "toggle from live should mute")
        mic.toggle(); settle()
        try expect(!mic.isMuted, "toggle from muted should unmute")
    }
    r.test("mute is idempotent (twice stays muted)") {
        try skipUnless(controllable, "no controllable input device")
        mic.setMuted(true); settle()
        mic.setMuted(true); settle()
        try expect(mic.isMuted, "double mute must stay muted, not flip")
    }
    r.test("unmute is idempotent (twice stays live)") {
        try skipUnless(controllable, "no controllable input device")
        mic.setMuted(false); settle()
        mic.setMuted(false); settle()
        try expect(!mic.isMuted, "double unmute must stay live")
    }
    r.test("onChange fires for both mute and unmute") {
        try skipUnless(controllable, "no controllable input device")
        var sawMuted = false, sawLive = false
        mic.setMuted(false); settle()
        mic.onChange = { m in if m { sawMuted = true } else { sawLive = true } }
        mic.setMuted(true)
        mic.setMuted(false)
        // allow async main-queue callbacks to drain
        let deadline = Date().addingTimeInterval(2.0)
        while (!sawMuted || !sawLive) && Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.05))
        }
        mic.onChange = nil
        try expect(sawMuted, "expected an onChange(true)")
        try expect(sawLive, "expected an onChange(false)")
    }
    r.test("full round trip returns to starting state") {
        try skipUnless(controllable, "no controllable input device")
        let start = mic.isMuted
        mic.setMuted(true); settle()
        mic.setMuted(false); settle()
        mic.setMuted(start); settle()
        try expectEqual(mic.isMuted, start)
    }

    // Restore whatever state the machine was in before this suite ran.
    if controllable { mic.setMuted(original); settle() }
}

exit(r.summary())
