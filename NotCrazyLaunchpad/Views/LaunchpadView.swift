import AppKit
import SwiftUI

/// Главное окно лаунчпада.
struct LaunchpadView: View {
    @StateObject private var scanner = AppScanner()
    @StateObject private var config = ConfigStore()
    @ObservedObject private var loc = LocalizationManager.shared

    @State private var searchText = ""
    @State private var selectedCategoryKey: String = DefaultCategories.allName

    @State private var openedFolderID: String? = nil
    @State private var showNewCategorySheet = false
    @State private var categoryToDelete: PendingCategoryDelete? = nil

    var body: some View {
        ZStack(alignment: .topTrailing) {
            BlurView()
                .ignoresSafeArea()

            // Главный контент скрываем, пока открыта папка: иначе его
            // .dropDestination перехватывают дропы поверх оверлея папки
            // (allowsHitTesting НЕ отключает drop, зарегистрированный на NSView).
            if openedFolderID == nil {
            VStack(spacing: 0) {
                // Шапка: поиск (с лупой) + кнопка «…».
                HStack(spacing: 12) {
                    SearchBarView(text: $searchText, onSubmit: launchFirstMatch)
                    moreMenu
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 10)

                separator   // поиск ↔ категории

                CategoryTabsView(
                    selected: $selectedCategoryKey,
                    onAddCategory: { showNewCategorySheet = true },
                    onRequestDelete: { id, name in
                        categoryToDelete = PendingCategoryDelete(id: id, name: name)
                    }
                )
                .padding(.vertical, 10)

                separator   // категории ↔ иконки

                AppGridView(
                    entries: gridEntries,
                    onReorderToCell: handleReorderToCell,
                    onReorderToEnd: handleReorderToEnd,
                    onMakeFolder: handleMakeFolder,
                    onDropAppOnFolder: handleDropOnFolder,
                    onOpenFolder: { openedFolderID = $0.id },
                    appContextActions: appContextActions,
                    appCloseAction: closeAction(for:),
                    appCloseHint: closeHint
                )
            }
            .transition(.opacity)
            }

            if let openedFolderID,
               let folder = config.config.folders.first(where: { $0.id == openedFolderID }) {
                FolderDetailView(
                    folder: folder,
                    apps: resolveApps(in: folder),
                    onClose: { self.openedFolderID = nil },
                    onLaunch: { app in
                        NSWorkspace.shared.open(app.url)
                        WindowManager.shared.hide()
                    },
                    onRemoveApp: { bundleID in
                        config.removeApp(bundleID, fromFolder: folder.id)
                        // Если папка опустела — закрываем оверлей.
                        if !config.config.folders.contains(where: { $0.id == folder.id }) {
                            self.openedFolderID = nil
                        }
                    },
                    onRename: { newName in
                        config.renameFolder(id: folder.id, to: newName)
                    },
                    onReorderInFolder: { sourceID, targetID in
                        guard let currentFolder = config.config.folders.first(where: { $0.id == folder.id }),
                              let sourceIdx = currentFolder.bundleIDs.firstIndex(of: sourceID),
                              let targetIdx = currentFolder.bundleIDs.firstIndex(of: targetID) else {
                            NSLog("NCL>> reorderInFolder skip: source/target not in folder")
                            return
                        }
                        config.moveAppInFolder(folder.id, from: sourceIdx, to: targetIdx)
                    },
                    categories: config.config.categories.sorted(by: { $0.order < $1.order }),
                    onAddToCategory: { appID, categoryID in
                        config.addApp(appID, toCategory: categoryID)
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            // Диалог новой категории — оверлеем внутри той же панели,
            // иначе .sheet открывает отдельное окно и наша панель теряет
            // key-статус → WindowManager её прячет.
            if showNewCategorySheet {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { showNewCategorySheet = false }

                NewCategorySheet(
                    onCreate: { name in
                        config.addCategory(name: name)
                        showNewCategorySheet = false
                    },
                    onCancel: { showNewCategorySheet = false }
                )
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.thickMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                )
                .shadow(radius: 30, y: 8)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            // Подтверждение удаления категории — тоже оверлеем внутри панели.
            if let pending = categoryToDelete {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { categoryToDelete = nil }

                VStack(alignment: .leading, spacing: 14) {
                    Text(loc.t("category.deleteTitle", pending.name))
                        .font(.system(size: 15, weight: .semibold))
                    Text(loc.t("category.deleteBody"))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    HStack {
                        Spacer()
                        Button(loc.t("common.cancel"), role: .cancel) { categoryToDelete = nil }
                            .keyboardShortcut(.cancelAction)
                        Button(loc.t("common.delete"), role: .destructive) {
                            config.deleteCategory(id: pending.id)
                            if selectedCategoryKey == pending.id {
                                selectedCategoryKey = DefaultCategories.allName
                            }
                            categoryToDelete = nil
                        }
                        .keyboardShortcut(.defaultAction)
                    }
                }
                .padding(20)
                .frame(width: 340)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(.thickMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                )
                .shadow(radius: 30, y: 8)
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }
        }
        .environmentObject(config)
        .environmentObject(scanner)
        .animation(.easeOut(duration: 0.18), value: openedFolderID)
        .animation(.easeOut(duration: 0.18), value: showNewCategorySheet)
        .animation(.easeOut(duration: 0.18), value: categoryToDelete)
    }

    /// Тонкий горизонтальный разделитель с отступами от краёв окна.
    private var separator: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(height: 1)
            .padding(.horizontal, 20)
    }

    @ViewBuilder
    private var moreMenu: some View {
        Menu {
            if selectedCategoryKey == DefaultCategories.hiddenName {
                Button(loc.t("menu.backToAll")) {
                    selectedCategoryKey = DefaultCategories.allName
                }
            } else {
                Button(loc.t("menu.showHidden")) {
                    selectedCategoryKey = DefaultCategories.hiddenName
                }
                .disabled(config.config.hidden.isEmpty)
            }

            Divider()

            Menu(loc.t("menu.language")) {
                ForEach(AppLanguage.allCases, id: \.self) { lang in
                    Button {
                        loc.language = lang
                    } label: {
                        let title = lang == .system ? loc.t("lang.system") : lang.nativeTitle
                        if loc.language == lang {
                            Label(title, systemImage: "checkmark")
                        } else {
                            Text(title)
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.white.opacity(0.85))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        // Кольцо рисуем на самом Menu (не внутри label) — иначе borderlessButton
        // не отображает фон/оверлей лейбла.
        .frame(width: 28, height: 28)
        .background(Circle().fill(Color.white.opacity(0.10)))
        .overlay(Circle().strokeBorder(Color.white.opacity(0.55), lineWidth: 1.5))
        .help(loc.t("menu.more"))
    }

    // MARK: - Derived state

    private var knownAppIDs: Set<String> {
        Set(scanner.apps.map(\.id))
    }

    private var appsByID: [String: AppItem] {
        Dictionary(uniqueKeysWithValues: scanner.apps.map { ($0.id, $0) })
    }

    /// Записи для текущего выбранного таба.
    private var gridEntries: [GridEntry] {
        let raw: [GridEntry]
        switch selectedCategoryKey {
        case DefaultCategories.allName:
            raw = allEntries()
        case DefaultCategories.hiddenName:
            raw = hiddenEntries()
        default:
            if let category = config.config.categories.first(where: { $0.id == selectedCategoryKey }) {
                raw = category.bundleIDs
                    .compactMap { appsByID[$0] }
                    .map { GridEntry.app($0) }
            } else {
                raw = []
            }
        }

        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return raw }
        return raw.filter { $0.displayName.localizedCaseInsensitiveContains(q) }
    }

    private func allEntries() -> [GridEntry] {
        let hiddenSet = Set(config.config.hidden)
        let layout = config.resolvedAllLayout(knownAppIDs: knownAppIDs)
        return layout.compactMap { entry -> GridEntry? in
            switch entry {
            case .app(let bid):
                if hiddenSet.contains(bid) { return nil }
                guard let app = appsByID[bid] else { return nil }
                return .app(app)
            case .folder(let fid):
                guard let folder = config.config.folders.first(where: { $0.id == fid }) else { return nil }
                return .folder(folder, contents: resolveApps(in: folder))
            }
        }
    }

    private func hiddenEntries() -> [GridEntry] {
        config.config.hidden
            .compactMap { appsByID[$0] }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            .map { GridEntry.app($0) }
    }

    private func resolveApps(in folder: Folder) -> [AppItem] {
        folder.bundleIDs.compactMap { appsByID[$0] }
    }

    // MARK: - Drop handlers

    private func handleReorderToCell(droppedRaw: String, targetRaw: String) {
        NSLog("NCL>> handleReorderToCell dropped=\(droppedRaw) target=\(targetRaw) tab=\(selectedCategoryKey)")
        guard openedFolderID == nil else { NSLog("NCL>>   skip: folder open"); return }
        guard let droppedPayload = DragPayload(rawValue: droppedRaw),
              let targetPayload = DragPayload(rawValue: targetRaw) else {
            NSLog("NCL>>   skip: bad payload")
            return
        }

        if selectedCategoryKey == DefaultCategories.allName {
            let layout = config.resolvedAllLayout(knownAppIDs: knownAppIDs)
            guard let sourceIdx = layout.firstIndex(where: { matches($0, droppedPayload) }),
                  let targetIdx = layout.firstIndex(where: { matches($0, targetPayload) }) else {
                NSLog("NCL>>   skip: source or target not found in layout (\(layout.count) entries)")
                return
            }
            NSLog("NCL>>   moveAllLayout from=\(sourceIdx) to=\(targetIdx)")
            config.moveAllLayout(from: sourceIdx, to: targetIdx, in: layout)
        } else if let category = config.config.categories.first(where: { $0.id == selectedCategoryKey }) {
            guard case .app(let appID) = droppedPayload,
                  case .app(let targetID) = targetPayload,
                  let sourceIdx = category.bundleIDs.firstIndex(of: appID),
                  let targetIdx = category.bundleIDs.firstIndex(of: targetID) else {
                NSLog("NCL>>   skip: in custom category, source/target not found")
                return
            }
            NSLog("NCL>>   moveCategoryApp '\(category.name)' from=\(sourceIdx) to=\(targetIdx)")
            config.moveCategoryApp(category.id, from: sourceIdx, to: targetIdx)
        }
    }

    private func handleReorderToEnd(droppedRaw: String) {
        NSLog("NCL>> handleReorderToEnd dropped=\(droppedRaw) tab=\(selectedCategoryKey)")
        guard openedFolderID == nil else { NSLog("NCL>>   skip: folder open"); return }
        guard let droppedPayload = DragPayload(rawValue: droppedRaw) else {
            NSLog("NCL>>   skip: bad payload")
            return
        }

        if selectedCategoryKey == DefaultCategories.allName {
            let layout = config.resolvedAllLayout(knownAppIDs: knownAppIDs)
            guard let sourceIdx = layout.firstIndex(where: { matches($0, droppedPayload) }) else {
                NSLog("NCL>>   skip: source not in layout (\(layout.count) entries)")
                return
            }
            NSLog("NCL>>   moveAllLayout from=\(sourceIdx) to=END(\(layout.count))")
            config.moveAllLayout(from: sourceIdx, to: layout.count, in: layout)
        } else if let category = config.config.categories.first(where: { $0.id == selectedCategoryKey }),
                  case .app(let appID) = droppedPayload,
                  let sourceIdx = category.bundleIDs.firstIndex(of: appID) {
            NSLog("NCL>>   moveCategoryApp '\(category.name)' from=\(sourceIdx) to=END(\(category.bundleIDs.count))")
            config.moveCategoryApp(category.id, from: sourceIdx, to: category.bundleIDs.count)
        }
    }

    private func matches(_ entry: LayoutEntry, _ payload: DragPayload) -> Bool {
        switch (entry, payload) {
        case (.app(let bid), .app(let pid)):       return bid == pid
        case (.folder(let fid), .folder(let pid)): return fid == pid
        default: return false
        }
    }

    private func handleMakeFolder(droppedBundleID: String, targetBundleID: String) {
        NSLog("NCL>> handleMakeFolder dropped=\(droppedBundleID) target=\(targetBundleID) tab=\(selectedCategoryKey)")
        guard selectedCategoryKey == DefaultCategories.allName else {
            // В кастомной категории — обращаемся как с reorder.
            if let category = config.config.categories.first(where: { $0.id == selectedCategoryKey }),
               let sourceIndex = category.bundleIDs.firstIndex(of: droppedBundleID),
               let targetIndex = category.bundleIDs.firstIndex(of: targetBundleID) {
                NSLog("NCL>>   custom-category reorder \(sourceIndex)→\(targetIndex)")
                config.moveCategoryApp(category.id, from: sourceIndex, to: targetIndex)
            }
            return
        }
        let layout = config.resolvedAllLayout(knownAppIDs: knownAppIDs)
        NSLog("NCL>>   createFolder merging=\(droppedBundleID) into=\(targetBundleID)")
        config.createFolder(
            merging: droppedBundleID,
            into: targetBundleID,
            currentLayout: layout
        )
    }

    private func handleDropOnFolder(droppedBundleID: String, folderID: String) {
        NSLog("NCL>> handleDropOnFolder app=\(droppedBundleID) folder=\(folderID)")
        let layout = config.resolvedAllLayout(knownAppIDs: knownAppIDs)
        config.addApp(droppedBundleID, toFolder: folderID, currentLayout: layout)
    }

    // MARK: - Context actions

    @ViewBuilder
    private func appContextActions(for app: AppItem) -> some View {
        if selectedCategoryKey != DefaultCategories.allName,
           let categoryID = config.config.categories.first(where: { $0.id == selectedCategoryKey })?.id {
            Button(loc.t("icon.removeFromCategory")) {
                config.removeApp(app.id, fromCategory: categoryID)
            }
        }
        Button(loc.t("icon.showInFinder")) {
            NSWorkspace.shared.activateFileViewerSelecting([app.url])
            WindowManager.shared.hide()
        }
    }

    private func appContextActions(_ app: AppItem) -> AnyView {
        AnyView(appContextActions(for: app))
    }

    // MARK: - Кнопка-крестик

    /// Возвращает действие крестика для иконки в текущем контексте.
    /// nil → крестик не отображается.
    private func closeAction(for app: AppItem) -> (() -> Void)? {
        switch selectedCategoryKey {
        case DefaultCategories.allName:
            return { config.hideApp(app.id) }
        case DefaultCategories.hiddenName:
            return { config.unhideApp(app.id) }
        default:
            guard let categoryID = config.config.categories.first(where: { $0.id == selectedCategoryKey })?.id
            else { return nil }
            return { config.removeApp(app.id, fromCategory: categoryID) }
        }
    }

    /// Подсказка для крестика — зависит от контекста.
    private var closeHint: String {
        switch selectedCategoryKey {
        case DefaultCategories.allName:    return loc.t("icon.hide")
        case DefaultCategories.hiddenName: return loc.t("icon.unhide")
        default:                           return loc.t("icon.removeFromCategory")
        }
    }

    // MARK: - Search

    private func launchFirstMatch() {
        if case .app(let app)? = gridEntries.first {
            NSWorkspace.shared.open(app.url)
            WindowManager.shared.hide()
        } else if case .folder(let folder, _)? = gridEntries.first {
            openedFolderID = folder.id
        }
    }
}

/// Категория, ожидающая подтверждения удаления.
struct PendingCategoryDelete: Equatable {
    let id: String
    let name: String
}
