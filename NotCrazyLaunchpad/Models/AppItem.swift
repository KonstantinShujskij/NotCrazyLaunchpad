import AppKit
import Foundation

/// Модель одного приложения, найденного в системе.
struct AppItem: Identifiable, Hashable {
    /// bundleID используется как уникальный идентификатор.
    let id: String
    let name: String
    let url: URL
    let icon: NSImage

    static func == (lhs: AppItem, rhs: AppItem) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}
