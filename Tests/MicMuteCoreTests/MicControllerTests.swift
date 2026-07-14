import XCTest
@testable import MicMuteCore

/// Exercises the real default input device. Every test snapshots the original
/// mute state in setUp and restores it in tearDown, so running the suite never
/// leaves the user's microphone in an unexpected state.
final class MicControllerTests: XCTestCase {
    private var mic: MicController!
    private var originalMuted: Bool = false

    override func setUpWithError() throws {
        mic = MicController()
        try XCTSkipUnless(mic.isControllable,
                          "No controllable default input device in this environment")
        originalMuted = mic.isMuted
    }

    override func tearDown() {
        // Always leave the mic the way we found it.
        mic?.setMuted(originalMuted)
        super.tearDown()
    }

    /// Give CoreAudio a brief moment to apply a property change before reading back.
    private func settle() {
        RunLoop.current.run(until: Date().addingTimeInterval(0.05))
    }

    func testSetMutedTrue_reportsMuted() {
        mic.setMuted(true)
        settle()
        XCTAssertTrue(mic.isMuted, "device should report muted after setMuted(true)")
    }

    func testSetMutedFalse_reportsUnmuted() {
        mic.setMuted(true); settle()
        mic.setMuted(false); settle()
        XCTAssertFalse(mic.isMuted, "device should report live after setMuted(false)")
    }

    func testToggle_flipsState() {
        mic.setMuted(false); settle()
        mic.toggle(); settle()
        XCTAssertTrue(mic.isMuted, "toggle from live should mute")
        mic.toggle(); settle()
        XCTAssertFalse(mic.isMuted, "toggle from muted should unmute")
    }

    func testIdempotentMute_staysMuted() {
        mic.setMuted(true); settle()
        mic.setMuted(true); settle()
        XCTAssertTrue(mic.isMuted, "muting twice must remain muted, not flip")
    }

    func testIdempotentUnmute_staysLive() {
        mic.setMuted(false); settle()
        mic.setMuted(false); settle()
        XCTAssertFalse(mic.isMuted)
    }

    func testOnChangeFires_onMuteAndUnmute() {
        let muted = expectation(description: "onChange(true)")
        let unmuted = expectation(description: "onChange(false)")
        muted.assertForOverFulfill = false
        unmuted.assertForOverFulfill = false

        mic.setMuted(false); settle()
        mic.onChange = { isMuted in (isMuted ? muted : unmuted).fulfill() }

        mic.setMuted(true)
        mic.setMuted(false)
        wait(for: [muted, unmuted], timeout: 2.0)
    }

    func testFullRoundTripRestoresOriginal() {
        let start = mic.isMuted
        mic.setMuted(true); settle()
        mic.setMuted(false); settle()
        mic.setMuted(start); settle()
        XCTAssertEqual(mic.isMuted, start, "round trip must return to the starting state")
    }
}
