import AppKit
import MicMuteCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let mic = MicController()
    private var shortcutItems: [HotKeyAction: NSMenuItem] = [:]
    private lazy var preferences: PreferencesWindowController = {
        let controller = PreferencesWindowController()
        controller.onChange = { [weak self] in self?.applyShortcuts() }
        return controller
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let menu = NSMenu()
        menu.addItem(withTitle: "Toggle Mute", action: #selector(toggle), keyEquivalent: "m")
            .target = self
        menu.addItem(.separator())
        let header = menu.addItem(withTitle: "Shortcuts", action: nil, keyEquivalent: "")
        header.isEnabled = false
        for action in HotKeyAction.allCases {
            let item = menu.addItem(withTitle: action.title, action: nil, keyEquivalent: "")
            item.isEnabled = false
            shortcutItems[action] = item
        }
        menu.addItem(withTitle: "Customize Shortcuts…", action: #selector(openPreferences), keyEquivalent: ",")
            .target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit \(AppInfo.displayName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        statusItem.menu = menu

        // Left-click on the icon toggles; the menu still opens via right/ctrl-click.
        if let button = statusItem.button {
            button.action = #selector(statusClicked)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        mic.onChange = { [weak self] muted in self?.render(muted: muted) }
        render(muted: mic.isMuted)

        applyShortcuts()
    }

    /// (Re)register every configured global hot-key and reflect it in the menu.
    private func applyShortcuts() {
        for action in HotKeyAction.allCases {
            HotKeyCenter.shared.unregister(id: action.hotKeyID)
            guard let shortcut = ShortcutStore.load(action) else {
                shortcutItems[action]?.title = "\(action.title):  —"
                continue
            }
            let registered = HotKeyCenter.shared.register(
                id: action.hotKeyID,
                keyCode: shortcut.keyCode,
                modifiers: shortcut.carbonModifiers) { [weak self] in
                    self?.perform(action)
                }
            shortcutItems[action]?.title = registered
                ? "\(action.title):  \(shortcut.display)"
                : "\(action.title):  \(shortcut.display) (unavailable)"
        }
    }

    private func perform(_ action: HotKeyAction) {
        switch action {
        case .toggle: mic.toggle()
        case .mute:   mic.setMuted(true)
        case .unmute: mic.setMuted(false)
        }
    }

    @objc private func openPreferences() { preferences.show() }

    @objc private func statusClicked() {
        let flags = NSApp.currentEvent?.modifierFlags ?? []
        if NSApp.currentEvent?.type == .rightMouseUp || flags.contains(.control) {
            // Show the menu on right-click / ctrl-click.
            statusItem.button?.performClick(nil)
        } else {
            toggle()
        }
    }

    @objc private func toggle() { mic.toggle() }

    private func render(muted: Bool) {
        guard let button = statusItem.button else { return }
        let symbol = muted ? "mic.slash.fill" : "mic.fill"
        let desc = muted ? "Microphone muted" : "Microphone live"
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: desc)

        if muted {
            // Force solid red. Template images ignore tint color in the menu bar,
            // so render a non-template, red-colored symbol instead.
            let config = NSImage.SymbolConfiguration(paletteColors: [.systemRed])
            button.image = image?.withSymbolConfiguration(config)
            button.image?.isTemplate = false
            button.contentTintColor = nil
        } else {
            // Live: template image auto-adapts to the menu bar (white on dark).
            image?.isTemplate = true
            button.image = image
            button.contentTintColor = nil
        }
        button.toolTip = muted ? "Mic muted — click to unmute" : "Mic live — click to mute"
    }
}
