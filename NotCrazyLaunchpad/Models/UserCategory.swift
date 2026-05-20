import Foundation

/// Пользовательская категория. Виртуальная "Все" не хранится здесь —
/// она рендерится из allLayout в AppConfig.
struct UserCategory: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var order: Int
    /// Список bundleID в порядке отображения.
    var bundleIDs: [String]

    init(
        id: String = UUID().uuidString,
        name: String,
        order: Int,
        bundleIDs: [String] = []
    ) {
        self.id = id
        self.name = name
        self.order = order
        self.bundleIDs = bundleIDs
    }
}
