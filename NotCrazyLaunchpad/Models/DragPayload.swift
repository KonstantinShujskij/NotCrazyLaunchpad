import Foundation

/// Содержимое drag-операции: приложение или папка.
/// Кодируется в строку с префиксом для передачи через
/// SwiftUI `.draggable(_:)` / `.dropDestination(for: String.self)`.
enum DragPayload: Equatable {
    case app(String)        // bundleID
    case folder(String)     // folder UUID
    case category(String)   // category UUID

    private static let appPrefix = "app:"
    private static let folderPrefix = "folder:"
    private static let categoryPrefix = "category:"

    var rawValue: String {
        switch self {
        case .app(let id):      return Self.appPrefix + id
        case .folder(let id):   return Self.folderPrefix + id
        case .category(let id): return Self.categoryPrefix + id
        }
    }

    init?(rawValue: String) {
        if rawValue.hasPrefix(Self.appPrefix) {
            self = .app(String(rawValue.dropFirst(Self.appPrefix.count)))
        } else if rawValue.hasPrefix(Self.folderPrefix) {
            self = .folder(String(rawValue.dropFirst(Self.folderPrefix.count)))
        } else if rawValue.hasPrefix(Self.categoryPrefix) {
            self = .category(String(rawValue.dropFirst(Self.categoryPrefix.count)))
        } else {
            return nil
        }
    }

    var debugLabel: String {
        switch self {
        case .app(let id):      return "app[\(id)]"
        case .folder(let id):   return "folder[\(id)]"
        case .category(let id): return "category[\(id)]"
        }
    }
}
