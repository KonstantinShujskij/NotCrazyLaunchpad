import Foundation

/// Запись в layout'е "Все": либо одиночное приложение, либо папка.
enum LayoutEntry: Codable, Hashable {
    case app(String)        // bundleID
    case folder(String)     // folder ID

    private enum CodingKeys: String, CodingKey { case kind, id }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .app(let id):
            try c.encode("app", forKey: .kind)
            try c.encode(id, forKey: .id)
        case .folder(let id):
            try c.encode("folder", forKey: .kind)
            try c.encode(id, forKey: .id)
        }
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let kind = try c.decode(String.self, forKey: .kind)
        let id = try c.decode(String.self, forKey: .id)
        switch kind {
        case "app":    self = .app(id)
        case "folder": self = .folder(id)
        default:
            throw DecodingError.dataCorruptedError(
                forKey: .kind, in: c,
                debugDescription: "Unknown LayoutEntry kind: \(kind)"
            )
        }
    }
}

/// Корневой конфиг приложения. Сохраняется в JSON.
struct AppConfig: Codable {
    /// Версия схемы — для будущих миграций.
    var version: Int = 1
    /// Пользовательские категории (без виртуальной "Все" и "Скрытые").
    var categories: [UserCategory] = []
    /// Папки. Сами не привязаны к категориям — живут в layout'е "Все".
    var folders: [Folder] = []
    /// Порядок отображения в табе "Все".
    var allLayout: [LayoutEntry] = []
    /// bundleID скрытых приложений. Не отображаются в "Все",
    /// но видны в виртуальном табе "Скрытые".
    var hidden: [String] = []

    private enum CodingKeys: String, CodingKey {
        case version, categories, folders, allLayout, hidden
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.version    = (try? c.decode(Int.self,            forKey: .version))    ?? 1
        self.categories = (try? c.decode([UserCategory].self, forKey: .categories)) ?? []
        self.folders    = (try? c.decode([Folder].self,       forKey: .folders))    ?? []
        self.allLayout  = (try? c.decode([LayoutEntry].self,  forKey: .allLayout))  ?? []
        self.hidden     = (try? c.decode([String].self,       forKey: .hidden))     ?? []
    }
}
