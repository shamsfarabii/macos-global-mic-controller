import AppKit
import MicMuteCore

/// One editable row: a label, the current binding, and Record / Clear buttons.
private final class ShortcutRow {
    let action: HotKeyAction
    let valueLabel: NSTextField
    let recordButton: NSButton

    init(action: HotKeyAction, valueLabel: NSTextField, recordButton: NSButton) {
        self.action = action
        self.valueLabel = valueLabel
        self.recordButton = recordButton
    }
}

/// Preferences window for recording and clearing global keyboard shortcuts.
final class PreferencesWindowController: NSWindowController, NSWindowDelegate {
    /// Fired whenever any binding changes, so the app re-registers its hot-keys.
    var onChange: (() -> Void)?

    private var rows: [ShortcutRow] = []
    private var monitor: Any?
    private var recordingRow: ShortcutRow?

    convenience init() {
        let rowH = 44, top = 56
        let height = top + rowH * HotKeyAction.allCases.count + 16
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: height),
            styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "\(AppInfo.displayName) Shortcuts"
        self.init(window: window)
        window.delegate = self
        window.center()
        buildUI(rowHeight: rowH, topInset: top)
    }

    private func buildUI(rowHeight: Int, topInset: Int) {
        guard let content = window?.contentView else { return }
        let H = Int(content.frame.height)

        let title = NSTextField(labelWithString: "Global shortcuts")
        title.font = .boldSystemFont(ofSize: 13)
        title.frame = NSRect(x: 20, y: H - 34, width: 400, height: 20)
        content.addSubview(title)

        let hint = NSTextField(labelWithString: "At least one modifier (⌘ ⌥ ⌃ ⇧) required.")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 20, y: H - 52, width: 400, height: 16)
        content.addSubview(hint)

        for (index, action) in HotKeyAction.allCases.enumerated() {
            let y = H - topInset - (index + 1) * rowHeight + 8

            let name = NSTextField(labelWithString: action.title)
            name.font = .systemFont(ofSize: 13)
            name.frame = NSRect(x: 20, y: y + 6, width: 90, height: 20)
            content.addSubview(name)

            let value = NSTextField(labelWithString: "")
            value.font = .monospacedSystemFont(ofSize: 15, weight: .medium)
            value.alignment = .center
            value.frame = NSRect(x: 116, y: y + 4, width: 120, height: 24)
            content.addSubview(value)

            let record = NSButton(title: "Record", target: self, action: #selector(recordTapped(_:)))
            record.bezelStyle = .rounded
            record.tag = index
            record.frame = NSRect(x: 248, y: y, width: 100, height: 30)
            content.addSubview(record)

            let clear = NSButton(title: "Clear", target: self, action: #selector(clearTapped(_:)))
            clear.bezelStyle = .rounded
            clear.tag = index
            clear.frame = NSRect(x: 352, y: y, width: 68, height: 30)
            content.addSubview(clear)

            rows.append(ShortcutRow(action: action, valueLabel: value, recordButton: record))
        }
        refreshLabels()
    }

    private func refreshLabels() {
        for row in rows {
            row.valueLabel.stringValue = ShortcutStore.load(row.action)?.display ?? "—"
        }
    }

    func show() {
        stopRecording()
        refreshLabels()
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func recordTapped(_ sender: NSButton) {
        let row = rows[sender.tag]
        if recordingRow === row { stopRecording(); return }
        startRecording(row)
    }

    @objc private func clearTapped(_ sender: NSButton) {
        stopRecording()
        let row = rows[sender.tag]
        ShortcutStore.clear(row.action)
        refreshLabels()
        onChange?()
    }

    private func startRecording(_ row: ShortcutRow) {
        stopRecording()
        recordingRow = row
        row.recordButton.title = "Type… (⎋)"
        row.valueLabel.stringValue = "…"

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self, let target = self.recordingRow else { return event }
            switch ShortcutRecorder.interpret(keyCode: event.keyCode,
                                              flags: event.modifierFlags,
                                              chars: event.charactersIgnoringModifiers) {
            case .cancel:
                self.stopRecording()
            case .ignore:
                break // keep listening
            case .capture(let shortcut):
                ShortcutStore.save(shortcut, for: target.action)
                self.stopRecording()
                self.refreshLabels()
                self.onChange?()
            }
            return nil // swallow so the combo doesn't leak elsewhere
        }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recordingRow = nil
        for row in rows { row.recordButton.title = "Record" }
        refreshLabels()
    }

    func windowWillClose(_ notification: Notification) { stopRecording() }
}
