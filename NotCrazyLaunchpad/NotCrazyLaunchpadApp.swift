import AppKit
import SwiftUI

@main
struct NotCrazyLaunchpadApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Сцены нет — приложение фоновое, окно создаёт AppDelegate.
        Settings {
            EmptyView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Дополнительная страховка: LSUIElement в Info.plist уже делает это,
        // но если ключ забыли — accessory-режим всё равно сработает.
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        WindowManager.shared.setupIfNeeded()

        HotKeyManager.shared.register {
            WindowManager.shared.toggle()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        HotKeyManager.shared.unregister()
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(
                systemSymbolName: "square.grid.3x3.fill",
                accessibilityDescription: "NotCrazyLaunchpad"
            )
            button.image?.isTemplate = true
        }

        let menu = NSMenu()

        let open = NSMenuItem(
            title: "Open Launchpad",
            action: #selector(openLaunchpad),
            keyEquivalent: ""
        )
        open.target = self
        menu.addItem(open)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Quit NotCrazyLaunchpad",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quit)

        item.menu = menu
        self.statusItem = item
    }

    @objc private func openLaunchpad() {
        WindowManager.shared.show()
    }
}
