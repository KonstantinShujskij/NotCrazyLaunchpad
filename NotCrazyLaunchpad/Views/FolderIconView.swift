import SwiftUI

/// Иконка папки. Мини-сетка 2×2 из первых четырёх вложенных иконок.
/// Перетаскиваема и принимает drop:
///  • приложение → внутрь папки
///  • папка → reorder (поменять позиции)
struct FolderIconView: View {
    let folder: Folder
    let contents: [AppItem]

    var onOpen: () -> Void
    /// Приложение брошено внутрь папки.
    var onDropApp: (_ droppedBundleID: String) -> Void
    /// Папка брошена на эту папку — reorder.
    var onReorder: ((_ droppedRawPayload: String) -> Void)? = nil
    var contextActions: (() -> AnyView)? = nil

    @State private var isHovering = false
    @State private var isTargeted = false

    var body: some View {
        Button(action: onOpen) {
            VStack(spacing: 4) {
                miniGrid
                    .frame(width: 72, height: 72)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.primary.opacity(0.18))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.accentColor, lineWidth: isTargeted ? 2 : 0)
                    )
                    .scaleEffect(isTargeted ? 0.92 : 1.0)
                    .background(hoverBackground)
                    .animation(.easeOut(duration: 0.15), value: isTargeted)

                Text(folder.name)
                    .font(.system(size: 12))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 104)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .draggable(DragPayload.folder(folder.id).rawValue) {
            miniGrid
                .frame(width: 72, height: 72)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.primary.opacity(0.25))
                )
        }
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first else {
                NSLog("NCL>> Folder[\(folder.id)] DROP: empty items")
                return false
            }
            guard let payload = DragPayload(rawValue: raw) else {
                NSLog("NCL>> Folder[\(folder.id)] DROP: bad payload=\(raw)")
                return false
            }
            // Папку саму на себя — нет.
            if case .folder(let id) = payload, id == folder.id {
                NSLog("NCL>> Folder[\(folder.id)] DROP: self → reject")
                return false
            }

            switch payload {
            case .app(let appID):
                NSLog("NCL>> Folder[\(folder.id)] DROP app[\(appID)] → ADD inside")
                onDropApp(appID)
                return true
            case .folder:
                NSLog("NCL>> Folder[\(folder.id)] DROP \(payload.debugLabel) → REORDER")
                onReorder?(raw)
                return true
            case .category:
                NSLog("NCL>> Folder[\(folder.id)] DROP category → reject")
                return false
            }
        } isTargeted: { isTargeted = $0 }
        .contextMenu {
            if let contextActions {
                contextActions()
            }
        }
    }

    private var miniGrid: some View {
        let preview = Array(contents.prefix(4))
        return LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible(), spacing: 4)],
            spacing: 4
        ) {
            ForEach(0..<4, id: \.self) { idx in
                if idx < preview.count {
                    Image(nsImage: preview[idx].icon)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 26, height: 26)
                } else {
                    Color.clear.frame(width: 26, height: 26)
                }
            }
        }
        .padding(8)
    }

    @ViewBuilder
    private var hoverBackground: some View {
        if isHovering && !isTargeted {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.primary.opacity(0.06))
                .padding(-6)
        }
    }
}
