import SwiftUI

/// Горизонтальный ряд табов категорий с кнопкой "+" в конце.
/// Каждый таб (кроме "Все") принимает drop bundleID — добавляет приложение в категорию.
struct CategoryTabsView: View {
    @EnvironmentObject private var config: ConfigStore
    @ObservedObject private var loc = LocalizationManager.shared

    @Binding var selected: String
    var onAddCategory: () -> Void
    /// Запрос на удаление категории — подтверждение показывает LaunchpadView.
    var onRequestDelete: (_ categoryID: String, _ name: String) -> Void = { _, _ in }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                tab(name: loc.t("tab.all"), categoryID: nil)

                ForEach(config.config.categories.sorted(by: { $0.order < $1.order })) { category in
                    tab(name: category.name, categoryID: category.id)
                }

                // "Скрытые" таб больше не показываем здесь — доступ через
                // меню "…" в правом верхнем углу панели.

                Button(action: onAddCategory) {
                    Image(systemName: "plus")
                        .font(.system(size: 12, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.06)))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .help(loc.t("category.addHelp"))
            }
            .padding(.horizontal, 24)
        }
    }

    @ViewBuilder
    private func tab(name: String, categoryID: String?) -> some View {
        TabButton(
            name: name,
            isSelected: selected == effectiveKey(for: name, id: categoryID),
            categoryID: categoryID
        ) {
            selected = effectiveKey(for: name, id: categoryID)
        } onDropApp: { rawPayload in
            // На таб категории принимаем только приложение.
            guard let categoryID,
                  let payload = DragPayload(rawValue: rawPayload),
                  case .app(let appID) = payload else {
                NSLog("NCL>> CategoryTab[\(name)] drop rejected: payload=\(rawPayload)")
                return false
            }
            NSLog("NCL>> CategoryTab[\(name)] drop app=\(appID) → addToCategory")
            config.addApp(appID, toCategory: categoryID)
            return true
        } onDropCategory: { draggedCategoryID in
            // Reorder: вставить перетянутую категорию на место этой.
            guard let thisCategoryID = categoryID,
                  thisCategoryID != draggedCategoryID else {
                NSLog("NCL>> CategoryTab[\(name)] drop category rejected: same or virtual")
                return false
            }
            let sorted = config.config.categories.sorted(by: { $0.order < $1.order })
            guard let srcIdx = sorted.firstIndex(where: { $0.id == draggedCategoryID }),
                  let dstIdx = sorted.firstIndex(where: { $0.id == thisCategoryID }) else {
                NSLog("NCL>> CategoryTab[\(name)] drop category: indices not found")
                return false
            }
            NSLog("NCL>> CategoryTab[\(name)] drop category src=\(srcIdx) dst=\(dstIdx)")
            config.moveCategory(from: srcIdx, to: dstIdx)
            return true
        } onDelete: {
            guard let categoryID else { return }
            onRequestDelete(categoryID, name)
        } onRename: { newName in
            guard let categoryID else { return }
            config.renameCategory(id: categoryID, to: newName)
        }
    }

    /// Используем имя для "Все" (он один) и id для остальных — чтобы переименование
    /// не сбивало выбранный таб.
    private func effectiveKey(for name: String, id: String?) -> String {
        id ?? DefaultCategories.allName
    }
}

private struct TabButton: View {
    let name: String
    let isSelected: Bool
    let categoryID: String?

    var onTap: () -> Void
    var onDropApp: (String) -> Bool
    var onDropCategory: (_ draggedCategoryID: String) -> Bool
    var onDelete: () -> Void
    var onRename: (String) -> Void

    @ObservedObject private var loc = LocalizationManager.shared
    @State private var isTargeted = false
    @State private var isRenaming = false
    @State private var isHovering = false
    @State private var draftName: String = ""

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Group {
                if isRenaming {
                    TextField(loc.t("category.namePlaceholder"), text: $draftName)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 120)
                        .onSubmit(commitRename)
                } else {
                    Button(action: onTap) {
                        Text(name)
                            .font(.system(size: 13, weight: .medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(background)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(Color.accentColor, lineWidth: isTargeted ? 2 : 0)
                            )
                            .foregroundStyle(isSelected ? .primary : .secondary)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Крестик появляется на ховере только у кастомных категорий.
            // ZStack гарантирует, что X внутри hit-area родителя — onHover не слетит.
            if isHovering, categoryID != nil, !isRenaming {
                Button(action: onDelete) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13, weight: .medium))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Color.white, Color.black.opacity(0.7))
                }
                .buttonStyle(.plain)
                .padding(.top, 1)
                .padding(.trailing, 3)
                .help(loc.t("category.deleteHelp"))
                .transition(.opacity.combined(with: .scale(scale: 0.7)))
            }
        }
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.12), value: isHovering)
        .modifier(CategoryDragModifier(categoryID: categoryID, name: name))
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first,
                  let payload = DragPayload(rawValue: raw) else { return false }
            switch payload {
            case .app:
                return onDropApp(raw)
            case .category(let draggedCID):
                return onDropCategory(draggedCID)
            case .folder:
                return false
            }
        } isTargeted: { isTargeted = $0 }
        .contextMenu {
            if categoryID != nil {
                Button(loc.t("category.rename")) { startRename() }
                Button(loc.t("category.delete"), role: .destructive, action: onDelete)
            }
        }
    }

    private var background: Color {
        if isTargeted { return Color.accentColor.opacity(0.25) }
        return isSelected ? Color.primary.opacity(0.18) : Color.primary.opacity(0.06)
    }

    private func startRename() {
        draftName = name
        isRenaming = true
    }

    private func commitRename() {
        onRename(draftName)
        isRenaming = false
    }
}

/// Делает таб draggable только если у него есть categoryID (кастомная).
/// Виртуальные ("Все"/"Скрытые") перетаскивать нельзя.
private struct CategoryDragModifier: ViewModifier {
    let categoryID: String?
    let name: String

    func body(content: Content) -> some View {
        if let categoryID {
            content.draggable(DragPayload.category(categoryID).rawValue) {
                Text(name)
                    .font(.system(size: 13, weight: .medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.thickMaterial))
            }
        } else {
            content
        }
    }
}
