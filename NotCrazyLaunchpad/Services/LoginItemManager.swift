import Foundation
import ServiceManagement

/// Автозапуск приложения при входе в систему через ServiceManagement (macOS 13+).
enum LoginItemManager {
    /// Включён ли автозапуск сейчас.
    static var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            return SMAppService.mainApp.status == .enabled
        }
        return false
    }

    /// Включает/выключает автозапуск. Возвращает true при успехе.
    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        guard #available(macOS 13.0, *) else {
            NSLog("NCL>> LoginItemManager: ServiceManagement требует macOS 13+")
            return false
        }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            NSLog("NCL>> LoginItemManager.setEnabled(\(enabled)) OK, status=\(SMAppService.mainApp.status.rawValue)")
            return true
        } catch {
            NSLog("NCL>> LoginItemManager.setEnabled(\(enabled)) FAILED: \(error)")
            return false
        }
    }
}
