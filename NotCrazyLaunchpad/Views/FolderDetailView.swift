import AppKit
import SwiftUI

/// Оверлей с содержимым открытой папки.
/// Клик в фон (вне иконок) — закрытие папки.
struct FolderDetailView: View {
    let folder: Folder
    let apps: [AppItem]

    var onClose: () -> Void
    var onLaunch: (AppItem) -> Void
    var onRemoveApp: (String) -> Void
    var onRename: (String) -> Void
    /// Перестановка внутри папки: source app dropped on target app.
    var onReorderInFolder: (_ sourceID: String, _ targetID: String) -> Void
    /// Категории для строки внутри папки (drag иконки на категорию).
    var categories: [UserCategory] = []
    /// Приложение из папки брошено на категорию → добавить в категорию.
    var onAddToCategory: (_ appID: String, _ categoryID: String) -> Void = { _, _ in }

    @ObservedObject private var loc = LocalizationManager.shared
    @State private var isEditingName = false
    @State private var draftName: String = ""

    // spacing=0 — ячейки соприкасаются, дропы в "промежуток" между иконками
    // попадают в ближайшую (не проваливаются в фон папки = drag-out).
    private let columns: [GridItem] = Array(
        repeating: GridItem(.flexible(), spacing: 0, alignment: .top),
        count: 5
    )

    var body: some View {
        ZStack {
            // Полупрозрачный затемняющий фон. Клик — закрыть папку.
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { onClose() }
                // Дроп на тёмный фон (вне иконок/чипов) — вынуть приложение из папки.
                // Иконки/чипы спереди и ловят дроп раньше; главная сетка под оверлеем
                // выключена (allowsHitTesting), так что сюда долетают только промахи.
                .dropDestination(for: String.self) { items, _ in
                    guard let raw = items.first,
                          let payload = DragPayload(rawValue: raw),
                          case .app(let appID) = payload else { return false }
                    NSLog("NCL>> FolderDetail bg drag-out app=\(appID)")
                    onRemoveApp(appID)
                    onClose()
                    return true
                }

            VStack(spacing: 12) {
                header
                if !categories.isEmpty {
                    categoryDropRow
                }
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 0) {
                        ForEach(apps) { app in
                            AppIconView(
                                app: app,
                                onReorder: { raw in
                                    guard let payload = DragPayload(rawValue: raw),
                                          case .app(let sourceID) = payload,
                                          sourceID != app.id else { return }
                                    NSLog("NCL>> FolderDetail reorder src=\(sourceID) tgt=\(app.id)")
                                    onReorderInFolder(sourceID, app.id)
                                },
                                // onMakeFolder намеренно не передаём — внутри
                                // папки нельзя создавать вложенные папки.
                                contextActions: {
                                    AnyView(
                                        Button(loc.t("folder.removeFromFolder")) {
                                            onRemoveApp(app.id)
                                        }
                                    )
                                },
                                onClose: { onRemoveApp(app.id) },
                                closeHint: loc.t("folder.removeFromFolder")
                            )
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                }
            }
            .frame(maxWidth: 760, maxHeight: 520)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.thickMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.primary.opacity(0.1), lineWidth: 1)
            )
            .shadow(radius: 30, y: 8)
            .padding(40)
        }
    }

    /// Горизонтальная строка категорий — перетащи иконку из папки на чип,
    /// чтобы добавить приложение в категорию.
    private var categoryDropRow: some View {
        HStack(spacing: 8) {
            ForEach(categories) { category in
                CategoryDropChip(name: category.name) { appID in
                    NSLog("NCL>> FolderDetail drop app=\(appID) → category \(category.name)")
                    onAddToCategory(appID, category.id)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 24)
    }

    @ViewBuilder
    private var header: some View {
        HStack {
            if isEditingName {
                TextField(loc.t("folder.namePlaceholder"), text: $draftName)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 240)
                    .onSubmit(commitRename)
                Button(loc.t("common.ok"), action: commitRename)
                    .keyboardShortcut(.defaultAction)
            } else {
                Text(folder.name)
                    .font(.system(size: 17, weight: .semibold))
                    .onTapGesture(count: 2) { startEditing() }
            }
            Spacer()
            Button {
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .padding(6)
                    .background(Circle().fill(Color.primary.opacity(0.1)))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 24)
        .padding(.top, 16)
    }

    private func startEditing() {
        draftName = folder.name
        isEditingName = true
    }

    private func commitRename() {
        onRename(draftName)
        isEditingName = false
    }
}

/// Чип категории с drop-зоной — принимает приложение и добавляет в категорию.
private struct CategoryDropChip: View {
    let name: String
    var onDropApp: (_ appID: String) -> Void

    @State private var isTargeted = false

    var body: some View {
        Text(name)
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isTargeted ? Color.accentColor.opacity(0.30) : Color.primary.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.accentColor, lineWidth: isTargeted ? 2 : 0)
            )
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
            .dropDestination(for: String.self) { items, _ in
                guard let raw = items.first,
                      let payload = DragPayload(rawValue: raw),
                      case .app(let appID) = payload else { return false }
                onDropApp(appID)
                return true
            } isTargeted: { isTargeted = $0 }
            .animation(.easeOut(duration: 0.12), value: isTargeted)
    }
}
