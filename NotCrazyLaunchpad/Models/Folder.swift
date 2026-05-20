import Foundation

/// Папка приложений. Хранит упорядоченный список bundleID.
struct Folder: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var bundleIDs: [String]

    init(id: String = UUID().uuidString, name: String, bundleIDs: [String]) {
        self.id = id
        self.name = name
        self.bundleIDs = bundleIDs
    }
}
