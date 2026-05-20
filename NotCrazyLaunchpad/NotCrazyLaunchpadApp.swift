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

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    private var loginItem: NSMenuItem?
    private var cornerItems: [NSMenuItem] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Дополнительная страховка: LSUIElement в Info.plist уже делает это,
        // но если ключ забыли — accessory-режим всё равно сработает.
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        WindowManager.shared.setupIfNeeded()

        HotKeyManager.shared.register {
            WindowManager.shared.toggle()
        }

        // Активный угол → показать лаунчпад.
        HotCornerManager.shared.onTrigger = {
            WindowManager.shared.show()
        }
        HotCornerManager.shared.start()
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
        menu.delegate = self

        let open = NSMenuItem(title: "Открыть", action: #selector(openLaunchpad), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        menu.addItem(.separator())

        // Автозапуск при входе.
        let login = NSMenuItem(title: "Запускать при входе", action: #selector(toggleLoginItem(_:)), keyEquivalent: "")
        login.target = self
        login.state = LoginItemManager.isEnabled ? .on : .off
        menu.addItem(login)
        self.loginItem = login

        // Активный угол (подменю).
        let cornerParent = NSMenuItem(title: "Активный угол", action: nil, keyEquivalent: "")
        let cornerMenu = NSMenu()
        cornerItems = []
        for corner in ScreenCorner.allCases {
            let mi = NSMenuItem(title: corner.title, action: #selector(selectHotCorner(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = corner.rawValue
            mi.state = (HotCornerManager.shared.corner == corner) ? .on : .off
            cornerMenu.addItem(mi)
            cornerItems.append(mi)
        }
        cornerParent.submenu = cornerMenu
        menu.addItem(cornerParent)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: "Выйти",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quit)

        item.menu = menu
        self.statusItem = item
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        // Обновляем галочки на случай внешних изменений.
        loginItem?.state = LoginItemManager.isEnabled ? .on : .off
        refreshCornerChecks()
    }

    // MARK: - Actions

    @objc private func openLaunchpad() {
        WindowManager.shared.show()
    }

    @objc private func toggleLoginItem(_ sender: NSMenuItem) {
        let newValue = !LoginItemManager.isEnabled
        LoginItemManager.setEnabled(newValue)
        sender.state = LoginItemManager.isEnabled ? .on : .off
    }

    @objc private func selectHotCorner(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let corner = ScreenCorner(rawValue: raw) else { return }
        HotCornerManager.shared.corner = corner
        refreshCornerChecks()
    }

    private func refreshCornerChecks() {
        for mi in cornerItems {
            let raw = mi.representedObject as? String
            mi.state = (raw == HotCornerManager.shared.corner.rawValue) ? .on : .off
        }
    }
}
