import Foundation
import Combine

/// Язык интерфейса. `.system` — по языку системы.
enum AppLanguage: String, CaseIterable {
    case system, en, ru, uk

    /// Родное имя языка для меню (для .system берётся из локализации).
    var nativeTitle: String {
        switch self {
        case .system: return ""
        case .en:     return "English"
        case .ru:     return "Русский"
        case .uk:     return "Українська"
        }
    }
}

/// Простая рантайм-локализация: язык по умолчанию = системный, можно сменить
/// через меню «…». Смена @Published языка перерисовывает SwiftUI-вью.
final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()

    private static let key = "appLanguage"

    @Published var language: AppLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.key) }
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: Self.key)
        language = raw.flatMap(AppLanguage.init(rawValue:)) ?? .system
    }

    /// Реальный код языка (en/ru/uk) с учётом .system.
    var resolved: String {
        if language != .system { return language.rawValue }
        let pref = Locale.preferredLanguages.first ?? "en"
        if pref.hasPrefix("ru") { return "ru" }
        if pref.hasPrefix("uk") { return "uk" }
        return "en"
    }

    /// Перевод по ключу. Доп. аргументы — для строк с %@.
    func t(_ key: String, _ args: CVarArg...) -> String {
        let lang = resolved
        let fmt = Self.strings[lang]?[key] ?? Self.strings["en"]?[key] ?? key
        return args.isEmpty ? fmt : String(format: fmt, arguments: args)
    }

    // MARK: - Словарь строк

    private static let strings: [String: [String: String]] = [
        "en": [
            "search.placeholder": "Applications",
            "tab.all": "All",
            "tab.hidden": "Hidden",
            "menu.more": "More",
            "menu.showHidden": "Show hidden apps",
            "menu.backToAll": "Back to all apps",
            "menu.language": "Language",
            "lang.system": "System",
            "icon.hide": "Hide",
            "icon.unhide": "Return to All",
            "icon.removeFromCategory": "Remove from category",
            "icon.showInFinder": "Show in Finder",
            "category.addHelp": "Add category",
            "category.rename": "Rename",
            "category.delete": "Delete",
            "category.deleteHelp": "Delete category",
            "category.deleteTitle": "Delete category “%@”?",
            "category.deleteBody": "Apps will stay in place — only the category is removed.",
            "common.cancel": "Cancel",
            "common.delete": "Delete",
            "common.create": "Create",
            "common.ok": "OK",
            "newCategory.title": "New category",
            "newCategory.name": "Name",
            "category.namePlaceholder": "Name",
            "folder.namePlaceholder": "Folder name",
            "folder.removeFromFolder": "Remove from folder",
            "menu.open": "Open",
            "menu.launchAtLogin": "Launch at login",
            "menu.activeCorner": "Active corner",
            "menu.hotkey": "Hotkey",
            "menu.quit": "Quit",
            "corner.none": "Off",
            "corner.topLeft": "Top-left",
            "corner.topRight": "Top-right",
            "corner.bottomLeft": "Bottom-left",
            "corner.bottomRight": "Bottom-right",
        ],
        "ru": [
            "search.placeholder": "Приложения",
            "tab.all": "Все",
            "tab.hidden": "Скрытые",
            "menu.more": "Ещё",
            "menu.showHidden": "Показать скрытые приложения",
            "menu.backToAll": "Вернуться ко всем приложениям",
            "menu.language": "Язык",
            "lang.system": "Системный",
            "icon.hide": "Скрыть",
            "icon.unhide": "Вернуть в «Все»",
            "icon.removeFromCategory": "Убрать из категории",
            "icon.showInFinder": "Показать в Finder",
            "category.addHelp": "Добавить категорию",
            "category.rename": "Переименовать",
            "category.delete": "Удалить",
            "category.deleteHelp": "Удалить категорию",
            "category.deleteTitle": "Удалить категорию «%@»?",
            "category.deleteBody": "Приложения останутся на месте — удалится только категория.",
            "common.cancel": "Отмена",
            "common.delete": "Удалить",
            "common.create": "Создать",
            "common.ok": "OK",
            "newCategory.title": "Новая категория",
            "newCategory.name": "Название",
            "category.namePlaceholder": "Имя",
            "folder.namePlaceholder": "Имя папки",
            "folder.removeFromFolder": "Убрать из папки",
            "menu.open": "Открыть",
            "menu.launchAtLogin": "Запускать при входе",
            "menu.activeCorner": "Активный угол",
            "menu.hotkey": "Хоткей",
            "menu.quit": "Выйти",
            "corner.none": "Выкл.",
            "corner.topLeft": "Левый верхний",
            "corner.topRight": "Правый верхний",
            "corner.bottomLeft": "Левый нижний",
            "corner.bottomRight": "Правый нижний",
        ],
        "uk": [
            "search.placeholder": "Програми",
            "tab.all": "Усі",
            "tab.hidden": "Приховані",
            "menu.more": "Ще",
            "menu.showHidden": "Показати приховані програми",
            "menu.backToAll": "Повернутися до всіх програм",
            "menu.language": "Мова",
            "lang.system": "Системна",
            "icon.hide": "Сховати",
            "icon.unhide": "Повернути в «Усі»",
            "icon.removeFromCategory": "Прибрати з категорії",
            "icon.showInFinder": "Показати у Finder",
            "category.addHelp": "Додати категорію",
            "category.rename": "Перейменувати",
            "category.delete": "Видалити",
            "category.deleteHelp": "Видалити категорію",
            "category.deleteTitle": "Видалити категорію «%@»?",
            "category.deleteBody": "Програми залишаться на місці — видалиться лише категорія.",
            "common.cancel": "Скасувати",
            "common.delete": "Видалити",
            "common.create": "Створити",
            "common.ok": "OK",
            "newCategory.title": "Нова категорія",
            "newCategory.name": "Назва",
            "category.namePlaceholder": "Ім'я",
            "folder.namePlaceholder": "Назва папки",
            "folder.removeFromFolder": "Прибрати з папки",
            "menu.open": "Відкрити",
            "menu.launchAtLogin": "Запускати при вході",
            "menu.activeCorner": "Активний кут",
            "menu.hotkey": "Гаряча клавіша",
            "menu.quit": "Вийти",
            "corner.none": "Вимк.",
            "corner.topLeft": "Лівий верхній",
            "corner.topRight": "Правий верхній",
            "corner.bottomLeft": "Лівий нижній",
            "corner.bottomRight": "Правий нижній",
        ],
    ]
}
