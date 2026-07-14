import Carbon.HIToolbox

// MARK: - Hot-key dispatch (testable, no Carbon)

/// Holds the id → action map and dispatches a press to exactly one handler.
/// Extracted from `HotKeyCenter` so the routing rule — a press only ever fires
/// its own action, never another's — can be unit-tested without real key events.
public final class HotKeyRouter {
    private(set) var handlers: [UInt32: () -> Void] = [:]

    public init() {}
    public func set(_ id: UInt32, _ action: @escaping () -> Void) { handlers[id] = action }
    public func remove(_ id: UInt32) { handlers[id] = nil }
    public func dispatch(_ id: UInt32) { handlers[id]?() }

    public var registeredIDs: Set<UInt32> { Set(handlers.keys) }
}

// MARK: - Global hot-keys (Carbon, no Accessibility permission required)

/// Registers any number of global hot-keys and routes each press to the handler
/// registered under its id via a single shared Carbon event handler.
public final class HotKeyCenter {
    public static let shared = HotKeyCenter()

    public let router = HotKeyRouter()         // exercised directly by tests
    private let signature = OSType(0x4d4d5554) // "MMUT"
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var installed = false

    public init() {}

    private func installHandlerIfNeeded() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                 eventKind: UInt32(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return noErr }
            var hkID = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject),
                              EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &hkID)
            let center = Unmanaged<HotKeyCenter>.fromOpaque(userData).takeUnretainedValue()
            center.router.dispatch(hkID.id)
            return noErr
        }, 1, &spec, selfPtr, nil)
    }

    /// Register (or replace) the hot-key for `id`. Returns false if the OS
    /// rejected the combo (e.g. already claimed by another app).
    @discardableResult
    public func register(id: UInt32, keyCode: UInt32, modifiers: UInt32,
                         action: @escaping () -> Void) -> Bool {
        installHandlerIfNeeded()
        unregister(id: id)
        var ref: EventHotKeyRef?
        let hkID = EventHotKeyID(signature: signature, id: id)
        let status = RegisterEventHotKey(keyCode, modifiers, hkID,
                                         GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else { return false }
        refs[id] = ref
        router.set(id, action)
        return true
    }

    public func unregister(id: UInt32) {
        if let ref = refs[id] { UnregisterEventHotKey(ref); refs[id] = nil }
        router.remove(id)
    }
}
