import AppKit
import Carbon.HIToolbox

// MARK: - Shortcut model

/// A recorded key combination, stored as a Carbon hot-key plus a display string.
public struct Shortcut: Codable, Equatable {
    public var keyCode: UInt32
    public var carbonModifiers: UInt32
    public var display: String

    public init(keyCode: UInt32, carbonModifiers: UInt32, display: String) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
        self.display = display
    }
}

/// The three independently-bindable actions.
public enum HotKeyAction: String, CaseIterable {
    case toggle, mute, unmute

    public var title: String {
        switch self {
        case .toggle: return "Toggle mute"
        case .mute:   return "Mute"
        case .unmute: return "Unmute"
        }
    }

    /// Unique Carbon hot-key id (must be non-zero and distinct per action).
    public var hotKeyID: UInt32 {
        switch self {
        case .toggle: return 1
        case .mute:   return 2
        case .unmute: return 3
        }
    }

    /// Only Toggle ships with a default binding; Mute/Unmute start unset.
    public var defaultShortcut: Shortcut? {
        guard self == .toggle else { return nil }
        return Shortcut(keyCode: UInt32(kVK_ANSI_M),
                        carbonModifiers: UInt32(controlKey | optionKey | cmdKey),
                        display: "⌃⌥⌘M")
    }

    public var storageKey: String { "\(AppInfo.bundleIdentifier).shortcut.\(rawValue)" }
}

// MARK: - Persistence

public enum ShortcutStore {
    /// Swappable so tests can run against an isolated defaults suite.
    public static var defaults: UserDefaults = .standard

    /// Returns the stored shortcut, the action default if never set, or nil if
    /// the user explicitly cleared it (persisted as empty data).
    public static func load(_ action: HotKeyAction) -> Shortcut? {
        guard let data = defaults.data(forKey: action.storageKey) else {
            return action.defaultShortcut
        }
        if data.isEmpty { return nil } // explicitly cleared
        return try? JSONDecoder().decode(Shortcut.self, from: data)
    }

    public static func save(_ shortcut: Shortcut, for action: HotKeyAction) {
        if let data = try? JSONEncoder().encode(shortcut) {
            defaults.set(data, forKey: action.storageKey)
        }
    }

    /// Clear the binding and remember that it was cleared.
    public static func clear(_ action: HotKeyAction) {
        defaults.set(Data(), forKey: action.storageKey)
    }

    /// Forget any override so the action falls back to its default.
    public static func reset(_ action: HotKeyAction) {
        defaults.removeObject(forKey: action.storageKey)
    }
}

// MARK: - Modifier / display helpers

/// Translate AppKit modifier flags into the Carbon bitmask `RegisterEventHotKey` expects.
public func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
    var mods: UInt32 = 0
    if flags.contains(.command) { mods |= UInt32(cmdKey) }
    if flags.contains(.option)  { mods |= UInt32(optionKey) }
    if flags.contains(.control) { mods |= UInt32(controlKey) }
    if flags.contains(.shift)   { mods |= UInt32(shiftKey) }
    return mods
}

/// Build a Cmd-menu-style display string (e.g. "⌃⌥⌘M") from a recorded event.
public func shortcutDisplay(flags: NSEvent.ModifierFlags, keyCode: UInt16, chars: String?) -> String {
    var s = ""
    if flags.contains(.control) { s += "⌃" }
    if flags.contains(.option)  { s += "⌥" }
    if flags.contains(.shift)   { s += "⇧" }
    if flags.contains(.command) { s += "⌘" }

    let special: [UInt16: String] = [
        UInt16(kVK_Space): "Space", UInt16(kVK_Return): "↩", UInt16(kVK_Tab): "⇥",
        UInt16(kVK_Delete): "⌫", UInt16(kVK_ForwardDelete): "⌦", UInt16(kVK_Escape): "⎋",
        UInt16(kVK_LeftArrow): "←", UInt16(kVK_RightArrow): "→",
        UInt16(kVK_UpArrow): "↑", UInt16(kVK_DownArrow): "↓",
        UInt16(kVK_Home): "↖", UInt16(kVK_End): "↘",
        UInt16(kVK_PageUp): "⇞", UInt16(kVK_PageDown): "⇟",
    ]
    if let name = special[keyCode] {
        s += name
    } else if let c = chars, !c.isEmpty, c != " " {
        s += c.uppercased()
    } else {
        s += "Key\(keyCode)"
    }
    return s
}

// MARK: - Recorder (pure decision logic, unit-tested)

public enum RecordResult: Equatable {
    case cancel                 // Escape with no modifiers → abort recording
    case ignore                 // no modifier held yet → keep listening
    case capture(Shortcut)      // a valid combo was pressed
}

public enum ShortcutRecorder {
    /// Interpret a key event during recording. Enforces the safety rule that a
    /// binding must include at least one modifier, so a bare key can never be
    /// captured and hijack normal typing.
    public static func interpret(keyCode: UInt16,
                                 flags: NSEvent.ModifierFlags,
                                 chars: String?) -> RecordResult {
        let mods = flags.intersection([.command, .option, .control, .shift])
        if keyCode == UInt16(kVK_Escape) && mods.isEmpty { return .cancel }
        let carbon = carbonModifiers(from: mods)
        guard carbon != 0 else { return .ignore }
        let display = shortcutDisplay(flags: mods, keyCode: keyCode, chars: chars)
        return .capture(Shortcut(keyCode: UInt32(keyCode), carbonModifiers: carbon, display: display))
    }
}
