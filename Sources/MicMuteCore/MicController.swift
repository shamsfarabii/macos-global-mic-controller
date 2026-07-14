import CoreAudio

// MARK: - CoreAudio microphone control

/// Wraps the system default input device and exposes a global mute toggle.
///
/// Most built-in and USB mics expose `kAudioDevicePropertyMute`. Some devices
/// (notably many Bluetooth headsets and aggregate devices) do not, so we fall
/// back to driving the input volume to 0 and restoring it on unmute.
public final class MicController {
    /// Called whenever the mute state changes (from us or from the outside).
    public var onChange: ((Bool) -> Void)?

    private var listenerDevice: AudioObjectID = kAudioObjectUnknown
    private var savedVolume: Float32 = 1.0

    public init() {
        installDefaultDeviceListener()
        installMuteListener()
    }

    // MARK: Public API

    public var isMuted: Bool {
        let device = defaultInputDevice()
        guard device != kAudioObjectUnknown else { return false }
        if let m = muteValue(device: device) {
            return m
        }
        // No mute property: treat volume ~0 as muted.
        if let v = inputVolume(device: device) {
            return v < 0.001
        }
        return false
    }

    /// True when there is a default input device we can actually mute (via the
    /// mute property or the volume fallback). Used to gate tests and UI.
    public var isControllable: Bool {
        let device = defaultInputDevice()
        guard device != kAudioObjectUnknown else { return false }
        if muteValue(device: device) != nil { return true }
        return inputVolume(device: device) != nil
    }

    public func toggle() { setMuted(!isMuted) }

    public func setMuted(_ muted: Bool) {
        let device = defaultInputDevice()
        guard device != kAudioObjectUnknown else { return }

        if setMuteProperty(device: device, muted: muted) {
            onChange?(muted)
            return
        }

        // Fallback: manipulate input volume.
        if muted {
            if let v = inputVolume(device: device), v > 0 { savedVolume = v }
            setInputVolume(device: device, volume: 0)
        } else {
            setInputVolume(device: device, volume: savedVolume > 0 ? savedVolume : 1.0)
        }
        onChange?(muted)
    }

    // MARK: Device lookup

    private func defaultInputDevice() -> AudioObjectID {
        var device = kAudioObjectUnknown
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &device)
        return device
    }

    // MARK: Mute property

    private func muteAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain)
    }

    private func muteValue(device: AudioObjectID) -> Bool? {
        var addr = muteAddress()
        guard AudioObjectHasProperty(device, &addr) else { return nil }
        var muted: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &muted)
        return status == noErr ? (muted != 0) : nil
    }

    private func setMuteProperty(device: AudioObjectID, muted: Bool) -> Bool {
        var addr = muteAddress()
        guard AudioObjectHasProperty(device, &addr) else { return false }
        var settable: DarwinBoolean = false
        guard AudioObjectIsPropertySettable(device, &addr, &settable) == noErr, settable.boolValue else {
            return false
        }
        var value: UInt32 = muted ? 1 : 0
        let size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectSetPropertyData(device, &addr, 0, nil, size, &value) == noErr
    }

    // MARK: Volume fallback

    private func volumeAddress() -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyVolumeScalar,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain)
    }

    private func inputVolume(device: AudioObjectID) -> Float32? {
        var addr = volumeAddress()
        guard AudioObjectHasProperty(device, &addr) else { return nil }
        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(device, &addr, 0, nil, &size, &volume)
        return status == noErr ? volume : nil
    }

    private func setInputVolume(device: AudioObjectID, volume: Float32) {
        var addr = volumeAddress()
        guard AudioObjectHasProperty(device, &addr) else { return }
        var value = volume
        let size = UInt32(MemoryLayout<Float32>.size)
        AudioObjectSetPropertyData(device, &addr, 0, nil, size, &value)
    }

    // MARK: Listeners (keep the menu bar in sync with external changes)

    private lazy var listenerBlock: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
        guard let self else { return }
        DispatchQueue.main.async { self.onChange?(self.isMuted) }
    }

    private func removeMuteListener() {
        guard listenerDevice != kAudioObjectUnknown else { return }
        var muteAddr = muteAddress()
        AudioObjectRemovePropertyListenerBlock(
            listenerDevice, &muteAddr, DispatchQueue.main, listenerBlock)
        var volAddr = volumeAddress()
        AudioObjectRemovePropertyListenerBlock(
            listenerDevice, &volAddr, DispatchQueue.main, listenerBlock)
        listenerDevice = kAudioObjectUnknown
    }

    private func installMuteListener() {
        removeMuteListener()
        let device = defaultInputDevice()
        guard device != kAudioObjectUnknown else { return }
        listenerDevice = device
        var muteAddr = muteAddress()
        AudioObjectAddPropertyListenerBlock(device, &muteAddr, DispatchQueue.main, listenerBlock)
        var volAddr = volumeAddress()
        AudioObjectAddPropertyListenerBlock(device, &volAddr, DispatchQueue.main, listenerBlock)
    }

    private func installDefaultDeviceListener() {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultInputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain)
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject), &addr, DispatchQueue.main) { [weak self] _, _ in
            guard let self else { return }
            // Re-attach mute listener to the new device, then refresh.
            self.installMuteListener()
            self.onChange?(self.isMuted)
        }
    }
}
