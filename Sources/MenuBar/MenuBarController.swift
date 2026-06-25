// Sources/MenuBar/MenuBarController.swift
import AppKit

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let onSettings: @MainActor () -> Void

    init(onSettings: @escaping @MainActor () -> Void) {
        self.onSettings = onSettings
    }

    func setup() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "diamond.fill", accessibilityDescription: "Notch Pro")
        item.button?.toolTip = "Notch Pro"

        let menu = NSMenu()

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = .command
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Notch Pro", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = .command
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
    }

    @objc private func openSettings() {
        onSettings()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
