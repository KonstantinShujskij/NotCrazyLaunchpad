import Foundation

/// View-model для одной ячейки сетки: приложение или папка с содержимым.
enum GridEntry: Identifiable, Hashable {
    case app(AppItem)
    case folder(Folder, contents: [AppItem])

    var id: String {
        switch self {
        case .app(let app):           return "app:" + app.id
        case .folder(let folder, _):  return "folder:" + folder.id
        }
    }

    var displayName: String {
        switch self {
        case .app(let app):              return app.name
        case .folder(let folder, _):     return folder.name
        }
    }
}
