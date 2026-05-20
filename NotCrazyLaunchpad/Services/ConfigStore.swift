import Combine
import Foundation

/// Загружает/сохраняет AppConfig из ~/Library/Application Support/NotCrazyLaunchpad/config.json.
/// Все мутации идут через методы — после каждой автоматически сохраняет.
final class ConfigStore: ObservableObject {
    @Published private(set) var config: AppConfig

    private let url: URL

    init(url: URL? = nil) {
        let target = url ?? Self.defaultURL
        self.url = target

        if let data = try? Data(contentsOf: target),
           let decoded = try? JSONDecoder().decode(AppConfig.self, from: data) {
            self.config = decoded
        } else {
            var fresh = AppConfig()
            fresh.categories = DefaultCategories.seed()
            self.config = fresh
            Self.persist(fresh, to: target)
        }
    }

    // MARK: - Persistence

    private static var defaultURL: URL {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("NotCrazyLaunchpad", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("config.json")
    }

    private func persist() {
        Self.persist(config, to: url)
    }

    private static func persist(_ config: AppConfig, to url: URL) {
        do {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(config)
            try data.write(to: url, options: .atomic)
        } catch {
            NSLog("ConfigStore: persist failed — \(error)")
        }
    }

    // MARK: - Категории

    func addCategory(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let order = (config.categories.map(\.order).max() ?? -1) + 1
        config.categories.append(UserCategory(name: trimmed, order: order))
        persist()
    }

    func renameCategory(id: String, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = config.categories.firstIndex(where: { $0.id == id }) else { return }
        config.categories[idx].name = trimmed
        persist()
    }

    func deleteCategory(id: String) {
        config.categories.removeAll { $0.id == id }
        persist()
    }

    /// Меняет порядок категорий. source/destination — индексы в
    /// отсортированном по order списке. Перенумеровывает .order у всех.
    func moveCategory(from source: Int, to destination: Int) {
        var sorted = config.categories.sorted(by: { $0.order < $1.order })
        guard source >= 0, source < sorted.count else {
            NSLog("NCL>> ConfigStore.moveCategory INVALID src=\(source) count=\(sorted.count)")
            return
        }
        let item = sorted.remove(at: source)
        let clamped = max(0, min(destination, sorted.count))
        sorted.insert(item, at: clamped)
        for idx in sorted.indices {
            sorted[idx].order = idx
        }
        config.categories = sorted
        NSLog("NCL>> ConfigStore.moveCategory src=\(source) dst=\(destination) clamped=\(clamped)")
        persist()
    }

    func addApp(_ bundleID: String, toCategory categoryID: String) {
        guard let idx = config.categories.firstIndex(where: { $0.id == categoryID }) else { return }
        if !config.categories[idx].bundleIDs.contains(bundleID) {
            config.categories[idx].bundleIDs.append(bundleID)
            persist()
        }
    }

    func removeApp(_ bundleID: String, fromCategory categoryID: String) {
        guard let idx = config.categories.firstIndex(where: { $0.id == categoryID }) else { return }
        config.categories[idx].bundleIDs.removeAll { $0 == bundleID }
        persist()
    }

    func moveCategoryApp(_ categoryID: String, from source: Int, to destination: Int) {
        guard let idx = config.categories.firstIndex(where: { $0.id == categoryID }) else { return }
        var ids = config.categories[idx].bundleIDs
        guard source >= 0, source < ids.count else { return }
        let item = ids.remove(at: source)
        let clamped = max(0, min(destination, ids.count))
        ids.insert(item, at: clamped)
        config.categories[idx].bundleIDs = ids
        persist()
    }

    /// Переставляет порядок приложения внутри папки (reorder в FolderDetailView).
    func moveAppInFolder(_ folderID: String, from source: Int, to destination: Int) {
        guard let idx = config.folders.firstIndex(where: { $0.id == folderID }) else {
            NSLog("NCL>> ConfigStore.moveAppInFolder folder not found id=\(folderID)")
            return
        }
        var ids = config.folders[idx].bundleIDs
        guard source >= 0, source < ids.count else {
            NSLog("NCL>> ConfigStore.moveAppInFolder INVALID src=\(source) count=\(ids.count)")
            return
        }
        let item = ids.remove(at: source)
        let clamped = max(0, min(destination, ids.count))
        ids.insert(item, at: clamped)
        config.folders[idx].bundleIDs = ids
        NSLog("NCL>> ConfigStore.moveAppInFolder DONE folder=\(folderID) src=\(source) dst=\(destination) clamped=\(clamped)")
        persist()
    }

    // MARK: - Layout "Все"

    /// Возвращает актуальный layout: добавляет недостающие приложения в конец,
    /// удаляет ссылки на пропавшие приложения/папки. Не сохраняет — это вычисление.
    func resolvedAllLayout(knownAppIDs: Set<String>) -> [LayoutEntry] {
        let folderIDs = Set(config.folders.map(\.id))
        let appsInFolders: Set<String> = Set(config.folders.flatMap(\.bundleIDs))

        // Чистим существующие записи.
        var existing: [LayoutEntry] = []
        var seenApps = Set<String>()
        var seenFolders = Set<String>()
        for entry in config.allLayout {
            switch entry {
            case .app(let bid):
                guard knownAppIDs.contains(bid),
                      !appsInFolders.contains(bid),
                      !seenApps.contains(bid) else { continue }
                seenApps.insert(bid)
                existing.append(.app(bid))
            case .folder(let fid):
                guard folderIDs.contains(fid),
                      !seenFolders.contains(fid) else { continue }
                seenFolders.insert(fid)
                existing.append(.folder(fid))
            }
        }

        // Папки, которых не было в layout, — в конец.
        for folder in config.folders where !seenFolders.contains(folder.id) {
            existing.append(.folder(folder.id))
        }

        // Новые приложения (которых нет ни в layout, ни в папках) — в конец.
        for appID in knownAppIDs
        where !seenApps.contains(appID) && !appsInFolders.contains(appID) {
            existing.append(.app(appID))
        }

        return existing
    }

    /// Сохраняет переданный layout как новый allLayout.
    func setAllLayout(_ layout: [LayoutEntry]) {
        if config.allLayout != layout {
            config.allLayout = layout
            persist()
        }
    }

    func moveAllLayout(from source: Int, to destination: Int, in current: [LayoutEntry]) {
        var layout = current
        guard source >= 0, source < layout.count else {
            NSLog("NCL>> ConfigStore.moveAllLayout INVALID source=\(source) count=\(layout.count)")
            return
        }
        let item = layout.remove(at: source)
        let clamped = max(0, min(destination, layout.count))
        layout.insert(item, at: clamped)
        NSLog("NCL>> ConfigStore.moveAllLayout DONE: src=\(source) dst=\(destination) clamped=\(clamped) finalSize=\(layout.count)")
        setAllLayout(layout)
    }

    // MARK: - Папки

    /// Создаёт папку из двух bundleID, заменяя в allLayout запись `targetBundleID` на папку
    /// и удаляя запись `droppedBundleID` (если была).
    @discardableResult
    func createFolder(
        merging droppedBundleID: String,
        into targetBundleID: String,
        currentLayout: [LayoutEntry],
        defaultName: String = "Папка"
    ) -> Folder? {
        guard droppedBundleID != targetBundleID else {
            NSLog("NCL>> ConfigStore.createFolder REJECT: same id")
            return nil
        }

        let folder = Folder(name: defaultName, bundleIDs: [targetBundleID, droppedBundleID])
        NSLog("NCL>> ConfigStore.createFolder NEW id=\(folder.id) contents=[\(targetBundleID), \(droppedBundleID)]")
        config.folders.append(folder)

        var layout = currentLayout
        layout.removeAll { entry in
            if case .app(let bid) = entry { return bid == droppedBundleID }
            return false
        }
        if let targetIdx = layout.firstIndex(where: {
            if case .app(let bid) = $0 { return bid == targetBundleID }
            return false
        }) {
            layout[targetIdx] = .folder(folder.id)
        } else {
            layout.append(.folder(folder.id))
        }
        config.allLayout = layout
        persist()
        return folder
    }

    func addApp(_ bundleID: String, toFolder folderID: String, currentLayout: [LayoutEntry]) {
        guard let idx = config.folders.firstIndex(where: { $0.id == folderID }) else { return }
        if !config.folders[idx].bundleIDs.contains(bundleID) {
            config.folders[idx].bundleIDs.append(bundleID)
        }
        var layout = currentLayout
        layout.removeAll { entry in
            if case .app(let bid) = entry { return bid == bundleID }
            return false
        }
        config.allLayout = layout
        persist()
    }

    /// Убирает приложение из папки и возвращает его в основной layout
    /// РЯДОМ с папкой (после неё; если папка опустела — на её место).
    func removeApp(_ bundleID: String, fromFolder folderID: String) {
        guard let folderIdx = config.folders.firstIndex(where: { $0.id == folderID }) else {
            NSLog("NCL>> ConfigStore.removeApp(fromFolder): folder not found id=\(folderID)")
            return
        }

        // Запоминаем позицию папки в layout ДО любых модификаций.
        let folderLayoutPosition = config.allLayout.firstIndex {
            if case .folder(let fid) = $0 { return fid == folderID }
            return false
        }

        config.folders[folderIdx].bundleIDs.removeAll { $0 == bundleID }

        let folderBecameEmpty = config.folders[folderIdx].bundleIDs.isEmpty
        if folderBecameEmpty {
            let removedID = config.folders[folderIdx].id
            config.folders.remove(at: folderIdx)
            config.allLayout.removeAll {
                if case .folder(let fid) = $0 { return fid == removedID }
                return false
            }
            NSLog("NCL>> ConfigStore.removeApp(fromFolder): folder emptied & removed")
        }

        // На случай если приложение каким-то образом уже в layout — убираем,
        // чтобы потом вставить в правильное место.
        config.allLayout.removeAll {
            if case .app(let bid) = $0 { return bid == bundleID }
            return false
        }

        // Вставляем рядом с тем местом, где была папка:
        //  • если папка осталась — сразу после неё (pos + 1)
        //  • если папка снеслась — на её бывшее место (pos, после
        //    удаления элементы за ней сдвинулись на 1 влево)
        let insertAt: Int
        if let pos = folderLayoutPosition {
            insertAt = folderBecameEmpty ? pos : pos + 1
        } else {
            insertAt = config.allLayout.count
        }
        let clamped = max(0, min(insertAt, config.allLayout.count))
        config.allLayout.insert(.app(bundleID), at: clamped)
        NSLog("NCL>> ConfigStore.removeApp(fromFolder) app=\(bundleID) inserted at \(clamped) (near folder pos \(folderLayoutPosition.map(String.init) ?? "nil"))")

        persist()
    }

    // MARK: - Скрытые приложения

    func isHidden(_ bundleID: String) -> Bool {
        config.hidden.contains(bundleID)
    }

    func hideApp(_ bundleID: String) {
        guard !config.hidden.contains(bundleID) else { return }
        config.hidden.append(bundleID)
        persist()
    }

    func unhideApp(_ bundleID: String) {
        let before = config.hidden.count
        config.hidden.removeAll { $0 == bundleID }
        if config.hidden.count != before { persist() }
    }

    func renameFolder(id: String, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let idx = config.folders.firstIndex(where: { $0.id == id }) else { return }
        config.folders[idx].name = trimmed
        persist()
    }
}
