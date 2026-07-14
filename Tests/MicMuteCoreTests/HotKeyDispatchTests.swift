import XCTest
import Carbon.HIToolbox
@testable import MicMuteCore

/// The routing rule that was previously broken: a press must fire ONLY its own
/// action. These run without real key events by driving the router directly.
final class HotKeyRouterTests: XCTestCase {

    func testDispatch_firesOnlyMatchingHandler() {
        let router = HotKeyRouter()
        var fired: [String] = []
        router.set(1) { fired.append("toggle") }
        router.set(2) { fired.append("mute") }
        router.set(3) { fired.append("unmute") }

        router.dispatch(2)
        XCTAssertEqual(fired, ["mute"], "only the id-2 handler should run")

        router.dispatch(3)
        XCTAssertEqual(fired, ["mute", "unmute"], "no cross-firing across ids")
    }

    func testDispatch_unknownIDIsNoOp() {
        let router = HotKeyRouter()
        var count = 0
        router.set(1) { count += 1 }
        router.dispatch(99)
        XCTAssertEqual(count, 0)
    }

    func testSet_replacesHandlerForSameID() {
        let router = HotKeyRouter()
        var value = 0
        router.set(1) { value = 10 }
        router.set(1) { value = 20 } // replace
        router.dispatch(1)
        XCTAssertEqual(value, 20)
        XCTAssertEqual(router.registeredIDs, [1], "replacing must not leave a duplicate")
    }

    func testRemove_stopsDispatch() {
        let router = HotKeyRouter()
        var count = 0
        router.set(1) { count += 1 }
        router.remove(1)
        router.dispatch(1)
        XCTAssertEqual(count, 0)
        XCTAssertTrue(router.registeredIDs.isEmpty)
    }
}

/// Best-effort integration against the real Carbon hot-key API. Registration can
/// legitimately fail in a headless session, so those cases skip rather than fail.
final class HotKeyCenterIntegrationTests: XCTestCase {

    func testRegisterAndDispatchRealHotKey() throws {
        let center = HotKeyCenter()
        var fired = false
        // ⌃⌥⌘F19 — an obscure combo unlikely to collide with anything.
        let ok = center.register(id: 42,
                                 keyCode: UInt32(kVK_F19),
                                 modifiers: UInt32(controlKey | optionKey | cmdKey)) { fired = true }
        try XCTSkipUnless(ok, "Carbon hot-key registration unavailable in this environment")

        // We cannot synthesize a real system hot-key press in a unit test, but we
        // can verify the id was routed into the dispatcher the OS callback uses.
        XCTAssertTrue(center.router.registeredIDs.contains(42))
        center.router.dispatch(42)
        XCTAssertTrue(fired, "registered handler must be reachable via the router")

        center.unregister(id: 42)
        XCTAssertFalse(center.router.registeredIDs.contains(42))
    }

    func testReRegisterSameIDReplacesCleanly() throws {
        let center = HotKeyCenter()
        let ok1 = center.register(id: 7, keyCode: UInt32(kVK_F18),
                                  modifiers: UInt32(controlKey | optionKey)) { }
        try XCTSkipUnless(ok1, "Carbon hot-key registration unavailable")
        let ok2 = center.register(id: 7, keyCode: UInt32(kVK_F17),
                                  modifiers: UInt32(controlKey | optionKey)) { }
        XCTAssertTrue(ok2, "re-registering an id should unregister the old one first and succeed")
        XCTAssertEqual(center.router.registeredIDs.filter { $0 == 7 }.count, 1)
        center.unregister(id: 7)
    }
}
