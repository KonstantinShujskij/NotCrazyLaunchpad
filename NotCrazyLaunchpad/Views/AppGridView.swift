import SwiftUI

/// Передаёт размер замеренной ячейки наверх в AppGridView.
private struct CellSizeKey: PreferenceKey {
    static let defaultValue: CGSize = .zero
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        let next = nextValue()
        if next.height > 0 { value = next }
    }
}

/// Сетка иконок. Рендерит GridEntry — приложения и папки.
struct AppGridView: View {
    let entries: [GridEntry]

    /// reorder при drop НА конкретную ячейку (иконку или папку).
    /// Передаёт raw-payload источника и raw-payload цели — handleReorder
    /// сам найдёт их позиции в layout по ID (работает корректно даже когда
    /// гридовские entries не совпадают с layout-индексами из-за скрытых).
    var onReorderToCell: ((_ droppedRaw: String, _ targetRaw: String) -> Void)? = nil

    /// reorder при drop в пустую область (хвост ряда или tail-зона) → в конец.
    var onReorderToEnd: ((_ droppedRaw: String) -> Void)? = nil

    /// Создать папку: приложение `droppedBundleID` + цель `targetBundleID`.
    var onMakeFolder: ((_ droppedBundleID: String, _ targetBundleID: String) -> Void)? = nil

    /// Drop приложения внутрь существующей папки.
    var onDropAppOnFolder: ((_ droppedBundleID: String, _ folderID: String) -> Void)? = nil

    var onOpenFolder: ((Folder) -> Void)? = nil
    var appContextActions: ((AppItem) -> AnyView)? = nil
    var appCloseAction: ((AppItem) -> (() -> Void)?)? = nil
    var appCloseHint: String = ""

    private let columnCount = 7
    // Spacing=0 — ячейки соприкасаются, нет мёртвых зон между иконками.
    // Фиксированная ширина ячейки. Иконка 80px центрируется внутри → визуальный
    // зазор между иконками = (cellWidth - 80). Сделано плотнее под оригинал:
    // cellWidth 114 → зазор ≈34px. spacing=0 + fixed width: ячейки соприкасаются.
    private let cellWidth: CGFloat = 114
    private let rowSpacing: CGFloat = 16
    private let verticalPadding: CGFloat = 16

    @State private var measuredCellSize: CGSize = CGSize(width: 114, height: 100)

    private var gridWidth: CGFloat { cellWidth * CGFloat(columnCount) }

    private var columns: [GridItem] {
        Array(
            repeating: GridItem(.fixed(cellWidth), spacing: 0, alignment: .top),
            count: columnCount
        )
    }

    /// Сколько пустых клеток до конца последнего ряда.
    private var trailingEmptySlots: Int {
        guard !entries.isEmpty else { return 0 }
        let remainder = entries.count % columnCount
        return remainder == 0 ? 0 : columnCount - remainder
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                LazyVGrid(columns: columns, spacing: rowSpacing) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                        cell(for: entry, at: index)
                            .background(
                                GeometryReader { cellGeo in
                                    Color.clear.preference(
                                        key: CellSizeKey.self,
                                        value: cellGeo.size
                                    )
                                }
                            )
                    }

                    // Пустые drop-клетки в хвосте последнего ряда → "в конец".
                    ForEach(0..<trailingEmptySlots, id: \.self) { slotIdx in
                        EmptyDropSlot(
                            height: measuredCellSize.height,
                            label: "trailing[\(slotIdx)]"
                        ) { raw in
                            NSLog("NCL>> trailing-slot[\(slotIdx)] drop payload=\(raw) → toEnd")
                            onReorderToEnd?(raw)
                        }
                    }
                }
                .frame(width: gridWidth)            // точная ширина сетки
                .frame(maxWidth: .infinity)         // центрируем по горизонтали
                .padding(.vertical, verticalPadding)

                // Tail-зона ниже сетки — для дропа в пустоту.
                EmptyDropSlot(
                    height: 70,
                    label: "tail",
                    fillWidth: true
                ) { raw in
                    NSLog("NCL>> tail drop payload=\(raw) → toEnd")
                    onReorderToEnd?(raw)
                }
            }
        }
        .onPreferenceChange(CellSizeKey.self) { newSize in
            if newSize.height > 0 && newSize.width > 0 {
                measuredCellSize = newSize
            }
        }
    }

    @ViewBuilder
    private func cell(for entry: GridEntry, at index: Int) -> some View {
        switch entry {
        case .app(let app):
            let targetRaw = DragPayload.app(app.id).rawValue
            AppIconView(
                app: app,
                onReorder: { raw in
                    NSLog("NCL>> AppCell[\(app.id)] idx=\(index) onReorder payload=\(raw) → toCell")
                    onReorderToCell?(raw, targetRaw)
                },
                onMakeFolder: { droppedBundleID in
                    NSLog("NCL>> AppCell[\(app.id)] idx=\(index) onMakeFolder dropped=\(droppedBundleID)")
                    onMakeFolder?(droppedBundleID, app.id)
                },
                contextActions: appContextActions.map { actions in
                    { actions(app) }
                },
                onClose: appCloseAction?(app),
                closeHint: appCloseHint
            )
        case .folder(let folder, let contents):
            let targetRaw = DragPayload.folder(folder.id).rawValue
            FolderIconView(
                folder: folder,
                contents: contents,
                onOpen: {
                    NSLog("NCL>> FolderCell[\(folder.id)] open")
                    onOpenFolder?(folder)
                },
                onDropApp: { droppedBundleID in
                    NSLog("NCL>> FolderCell[\(folder.id)] onDropApp \(droppedBundleID)")
                    onDropAppOnFolder?(droppedBundleID, folder.id)
                },
                onReorder: { raw in
                    NSLog("NCL>> FolderCell[\(folder.id)] idx=\(index) onReorder payload=\(raw) → toCell")
                    onReorderToCell?(raw, targetRaw)
                }
            )
        }
    }
}

/// Невидимая drop-клетка для пустого пространства.
private struct EmptyDropSlot: View {
    let height: CGFloat
    let label: String
    var fillWidth: Bool = false
    var onDrop: (_ rawPayload: String) -> Void

    @State private var isTargeted = false

    var body: some View {
        Color.clear
            .frame(maxWidth: fillWidth ? .infinity : nil, minHeight: height)
            .contentShape(Rectangle())
            .overlay {
                if isTargeted {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.accentColor.opacity(0.6), style: StrokeStyle(lineWidth: 2, dash: [6]))
                        .padding(6)
                }
            }
            .dropDestination(for: String.self) { items, _ in
                guard let raw = items.first else { return false }
                onDrop(raw)
                return true
            } isTargeted: { newValue in
                if newValue != isTargeted {
                    NSLog("NCL>> EmptySlot[\(label)] isTargeted=\(newValue)")
                }
                isTargeted = newValue
            }
    }
}
