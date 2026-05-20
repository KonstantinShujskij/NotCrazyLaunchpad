import AppKit
import Carbon.HIToolbox

/// Регистрирует глобальный системный хоткей через Carbon API.
/// Singleton. Дефолтная комбинация — ⌘ + Space.
/// ВНИМАНИЕ: ⌘+Space по умолчанию занят Spotlight — его нужно освободить в
/// Системных настройках, иначе RegisterEventHotKey вернёт ошибку.
final class HotKeyManager {
    static let shared = HotKeyManager()

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var callback: (() -> Void)?

    /// Сигнатура 'NCLP' и id=1 — уникальный идентификатор нашего хоткея в системе.
    private let hotKeyID = EventHotKeyID(signature: 0x4E_43_4C_50, id: 1)

    private init() {}

    /// Регистрирует хоткей. Если уже зарегистрирован — заменяет.
    /// - Parameters:
    ///   - keyCode: Carbon key code. По умолчанию 49 (Space).
    ///   - modifiers: Carbon-флаги модификаторов. По умолчанию ⌘.
    ///   - callback: вызывается на главном потоке при срабатывании.
    func register(
        keyCode: UInt32 = UInt32(kVK_Space),
        modifiers: UInt32 = UInt32(cmdKey),
        callback: @escaping () -> Void
    ) {
        unregister()
        self.callback = callback

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: OSType(kEventHotKeyPressed)
        )

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { (_, eventRef, userData) -> OSStatus in
                guard let eventRef, let userData else { return noErr }
                var receivedID = EventHotKeyID()
                let status = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &receivedID
                )
                guard status == noErr else { return noErr }
                let manager = Unmanaged<HotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    manager.callback?()
                }
                return noErr
            },
            1, &eventType, selfPtr, &eventHandler
        )

        guard installStatus == noErr else {
            NSLog("HotKeyManager: InstallEventHandler failed with \(installStatus)")
            return
        }

        let registerStatus = RegisterEventHotKey(
            keyCode, modifiers, hotKeyID,
            GetApplicationEventTarget(), 0, &hotKeyRef
        )

        if registerStatus != noErr {
            NSLog("HotKeyManager: RegisterEventHotKey failed with \(registerStatus)")
        }
    }

    /// Перерегистрирует хоткей с новыми клавишами, сохраняя текущий callback.
    func updateShortcut(keyCode: UInt32, modifiers: UInt32) {
        guard let cb = callback else { return }
        register(keyCode: keyCode, modifiers: modifiers, callback: cb)
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let handler = eventHandler {
            RemoveEventHandler(handler)
            eventHandler = nil
        }
        callback = nil
    }
}

/// Пресет глобального хоткея. Хранится выбранный id в UserDefaults.
struct HotKeyShortcut: Equatable {
    let id: String
    let keyCode: UInt32
    let modifiers: UInt32
    let title: String

    static let presets: [HotKeyShortcut] = [
        .init(id: "cmd-space",       keyCode: UInt32(kVK_Space), modifiers: UInt32(cmdKey),               title: "⌘ Space"),
        .init(id: "cmd-shift-space", keyCode: UInt32(kVK_Space), modifiers: UInt32(cmdKey | shiftKey),    title: "⇧⌘ Space"),
        .init(id: "opt-space",       keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey),            title: "⌥ Space"),
        .init(id: "ctrl-space",      keyCode: UInt32(kVK_Space), modifiers: UInt32(controlKey),           title: "⌃ Space"),
        .init(id: "cmd-opt-space",   keyCode: UInt32(kVK_Space), modifiers: UInt32(cmdKey | optionKey),   title: "⌥⌘ Space"),
    ]

    static let fallback = presets[0]

    private static let defaultsKey = "hotKeyShortcut"

    /// Текущий выбранный хоткей (из UserDefaults, иначе ⌘Space).
    static var current: HotKeyShortcut {
        let id = UserDefaults.standard.string(forKey: defaultsKey)
        return presets.first(where: { $0.id == id }) ?? fallback
    }

    static func save(_ shortcut: HotKeyShortcut) {
        UserDefaults.standard.set(shortcut.id, forKey: defaultsKey)
    }
}
