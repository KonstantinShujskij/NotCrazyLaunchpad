import Foundation

/// Стартовый набор категорий — используется ConfigStore при первом запуске,
/// когда на диске ещё нет config.json.
enum DefaultCategories {
    /// Имя виртуального таба "Все" (никогда не сохраняется в конфиг).
    static let allName = "Все"

    /// Имя виртуального таба "Скрытые" — показывает скрытые приложения.
    static let hiddenName = "Скрытые"

    static func seed() -> [UserCategory] {
        [
            UserCategory(name: "Разработка", order: 0, bundleIDs: [
                "com.microsoft.VSCode",
                "com.apple.dt.Xcode",
                "com.apple.Terminal",
                "com.postmanlabs.mac",
                "com.mongodb.compass",
                "org.filezilla-project.filezilla",
            ]),
            UserCategory(name: "Общение", order: 1, bundleIDs: [
                "org.telegram.desktop",
                "ru.keepcoder.Telegram",
                "com.hnc.Discord",
                "com.apple.MobileSMS",
                "com.apple.mail",
            ]),
            UserCategory(name: "Браузеры", order: 2, bundleIDs: [
                "com.google.Chrome",
                "com.apple.Safari",
                "org.mozilla.firefox",
                "company.thebrowser.Browser",
                "com.brave.Browser",
            ]),
        ]
    }
}
