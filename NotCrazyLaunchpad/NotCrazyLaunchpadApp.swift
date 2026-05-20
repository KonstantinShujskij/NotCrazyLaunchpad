import AppKit
import Combine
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
    private var hotKeyItems: [NSMenuItem] = []
    private var langItems: [NSMenuItem] = []
    private var languageCancellable: AnyCancellable?

    private func t(_ key: String) -> String { LocalizationManager.shared.t(key) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Дополнительная страховка: LSUIElement в Info.plist уже делает это,
        // но если ключ забыли — accessory-режим всё равно сработает.
        NSApp.setActivationPolicy(.accessory)

        setupStatusItem()
        WindowManager.shared.setupIfNeeded()

        let sc = HotKeyShortcut.current
        HotKeyManager.shared.register(keyCode: sc.keyCode, modifiers: sc.modifiers) {
            WindowManager.shared.toggle()
        }

        // Активный угол → показать лаунчпад.
        HotCornerManager.shared.onTrigger = {
            WindowManager.shared.show()
        }
        HotCornerManager.shared.start()

        // Перестраиваем меню при смене языка.
        languageCancellable = LocalizationManager.shared.$language
            .dropFirst()
            .sink { [weak self] _ in
                self?.statusItem?.menu = self?.buildMenu()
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
        item.menu = buildMenu()
        self.statusItem = item
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let open = NSMenuItem(title: t("menu.open"), action: #selector(openLaunchpad), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        menu.addItem(.separator())

        // Автозапуск при входе.
        let login = NSMenuItem(title: t("menu.launchAtLogin"), action: #selector(toggleLoginItem(_:)), keyEquivalent: "")
        login.target = self
        login.state = LoginItemManager.isEnabled ? .on : .off
        menu.addItem(login)
        self.loginItem = login

        // Язык (подменю).
        let langParent = NSMenuItem(title: t("menu.language"), action: nil, keyEquivalent: "")
        let langMenu = NSMenu()
        langItems = []
        for lang in AppLanguage.allCases {
            let title = lang == .system ? t("lang.system") : lang.nativeTitle
            let mi = NSMenuItem(title: title, action: #selector(selectLanguage(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = lang.rawValue
            mi.state = (LocalizationManager.shared.language == lang) ? .on : .off
            langMenu.addItem(mi)
            langItems.append(mi)
        }
        langParent.submenu = langMenu
        menu.addItem(langParent)

        // Активный угол (подменю).
        let cornerParent = NSMenuItem(title: t("menu.activeCorner"), action: nil, keyEquivalent: "")
        let cornerMenu = NSMenu()
        cornerItems = []
        for corner in ScreenCorner.allCases {
            let mi = NSMenuItem(title: t(corner.localizationKey), action: #selector(selectHotCorner(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = corner.rawValue
            mi.state = (HotCornerManager.shared.corner == corner) ? .on : .off
            cornerMenu.addItem(mi)
            cornerItems.append(mi)
        }
        cornerParent.submenu = cornerMenu
        menu.addItem(cornerParent)

        // Хоткей (подменю).
        let hotKeyParent = NSMenuItem(title: t("menu.hotkey"), action: nil, keyEquivalent: "")
        let hotKeyMenu = NSMenu()
        hotKeyItems = []
        for preset in HotKeyShortcut.presets {
            let mi = NSMenuItem(title: preset.title, action: #selector(selectHotKey(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = preset.id
            mi.state = (HotKeyShortcut.current.id == preset.id) ? .on : .off
            hotKeyMenu.addItem(mi)
            hotKeyItems.append(mi)
        }
        hotKeyParent.submenu = hotKeyMenu
        menu.addItem(hotKeyParent)

        menu.addItem(.separator())

        let quit = NSMenuItem(
            title: t("menu.quit"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        menu.addItem(quit)

        return menu
    }

    // MARK: - NSMenuDelegate

    func menuWillOpen(_ menu: NSMenu) {
        // Обновляем галочки на случай внешних изменений.
        loginItem?.state = LoginItemManager.isEnabled ? .on : .off
        refreshCornerChecks()
        refreshHotKeyChecks()
        refreshLangChecks()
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

    @objc private func selectHotKey(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let preset = HotKeyShortcut.presets.first(where: { $0.id == id }) else { return }
        HotKeyShortcut.save(preset)
        HotKeyManager.shared.updateShortcut(keyCode: preset.keyCode, modifiers: preset.modifiers)
        refreshHotKeyChecks()
    }

    private func refreshHotKeyChecks() {
        for mi in hotKeyItems {
            let id = mi.representedObject as? String
            mi.state = (id == HotKeyShortcut.current.id) ? .on : .off
        }
    }

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let lang = AppLanguage(rawValue: raw) else { return }
        // Меню перестроится автоматически через languageCancellable.
        LocalizationManager.shared.language = lang
    }

    private func refreshLangChecks() {
        for mi in langItems {
            let raw = mi.representedObject as? String
            mi.state = (raw == LocalizationManager.shared.language.rawValue) ? .on : .off
        }
    }
}
