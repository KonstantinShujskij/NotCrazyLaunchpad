import AppKit
import SwiftUI

/// Что произойдёт при отпускании drag над иконкой.
private enum DropMode {
    /// Быстрое отпускание — переставить.
    case reorder
    /// Удержание ≥ holdThreshold — создать папку.
    case folder
}

/// Одна иконка приложения с подписью. Перетаскиваема и принимает другие иконки/папки.
///
/// Drop-зоны двухуровневые:
///  • **внутренняя** на самой иконке (80×80) — отслеживает удержание и
///    может создать папку;
///  • **внешняя** на всей ячейке — принимает дроп в visual gap
///    (padding ячейки) и всегда делает reorder, никогда папку.
struct AppIconView: View {
    let app: AppItem

    var onReorder: ((_ droppedRawPayload: String) -> Void)? = nil
    var onMakeFolder: ((_ droppedBundleID: String) -> Void)? = nil
    var contextActions: (() -> AnyView)? = nil
    var onClose: (() -> Void)? = nil
    var closeHint: String = ""

    private let holdThresholdSec: TimeInterval = 0.5

    @State private var isHovering = false
    @State private var isInnerTargeted = false
    @State private var dropMode: DropMode = .reorder
    @State private var hoverStartTime: Date?
    @State private var holdTask: Task<Void, Never>?
    @State private var clearHoverTask: Task<Void, Never>?

    var body: some View {
        Button {
            launch()
        } label: {
            VStack(spacing: 4) {
                iconWithInnerDrop

                Text(app.name)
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
        .draggable(DragPayload.app(app.id).rawValue) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 72, height: 72)
        }
        // ВНЕШНЯЯ drop-зона — на всю ячейку (включая padding между иконками).
        // Всегда reorder, никогда папку.
        .dropDestination(for: String.self) { items, _ in
            guard let raw = items.first,
                  let payload = DragPayload(rawValue: raw) else { return false }
            if case .app(let id) = payload, id == app.id { return false }
            NSLog("NCL>> AppIcon[\(app.id)] OUTER drop payload=\(payload.debugLabel) → REORDER")
            onReorder?(raw)
            return true
        }
        .contextMenu {
            if let contextActions {
                contextActions()
            }
        }
    }

    /// Иконка 80×80 с внутренней drop-зоной для hold-folder детекции.
    private var iconWithInnerDrop: some View {
        Image(nsImage: app.icon)
            .resizable()
            .interpolation(.high)
            .frame(width: 72, height: 72)
            // ВНУТРЕННЯЯ drop-зона — только центральные 72×72 иконки.
            // Тут работает hold-таймер для создания папки.
            .dropDestination(for: String.self) { items, _ in
                guard let raw = items.first,
                      let payload = DragPayload(rawValue: raw) else { return false }
                if case .app(let id) = payload, id == app.id { return false }

                let elapsed = hoverStartTime.map { Date().timeIntervalSince($0) } ?? 0
                // Folder-mode имеет смысл только когда onMakeFolder задан
                // (в FolderDetailView он nil — там нельзя создавать вложенные папки).
                let canMakeFolder = onMakeFolder != nil
                let isFolder: Bool
                switch payload {
                case .app:      isFolder = canMakeFolder && ((dropMode == .folder) || (elapsed >= holdThresholdSec))
                case .folder:   isFolder = false
                case .category: isFolder = false
                }

                NSLog("NCL>> AppIcon[\(app.id)] INNER drop payload=\(payload.debugLabel) elapsed=\(String(format: "%.2f", elapsed))s dropMode=\(dropMode == .folder ? "folder" : "reorder") canMakeFolder=\(canMakeFolder) → \(isFolder ? "FOLDER" : "REORDER")")

                resetState()

                if isFolder, case .app(let id) = payload, let mkFolder = onMakeFolder {
                    mkFolder(id)
                } else {
                    onReorder?(raw)
                }
                return true
            } isTargeted: { targeted in
                if targeted {
                    clearHoverTask?.cancel()
                    clearHoverTask = nil

                    if hoverStartTime == nil {
                        hoverStartTime = Date()
                        // Hold-таймер запускаем только если можно создавать папки.
                        // В FolderDetailView (onMakeFolder=nil) — без визуального
                        // обмана пользователя.
                        if onMakeFolder != nil {
                            NSLog("NCL>> AppIcon[\(app.id)] INNER targeted on, start hold timer")
                            holdTask?.cancel()
                            holdTask = Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(Int(holdThresholdSec * 1000)))
                                if !Task.isCancelled, hoverStartTime != nil {
                                    NSLog("NCL>> AppIcon[\(app.id)] hold ≥\(holdThresholdSec)s → dropMode=.folder")
                                    dropMode = .folder
                                }
                            }
                        } else {
                            NSLog("NCL>> AppIcon[\(app.id)] INNER targeted on (no folder mode)")
                        }
                    }
                    isInnerTargeted = true
                } else {
                    NSLog("NCL>> AppIcon[\(app.id)] INNER targeted off (defer 120ms)")
                    clearHoverTask?.cancel()
                    clearHoverTask = Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(120))
                        if !Task.isCancelled {
                            NSLog("NCL>> AppIcon[\(app.id)] clear confirmed")
                            resetState()
                        }
                    }
                }
            }
            .scaleEffect(isInnerTargeted && dropMode == .folder ? 0.85 : 1.0)
            .background(targetBackground)
            .overlay(alignment: .topTrailing) { closeButton }
            .animation(.easeOut(duration: 0.15), value: isInnerTargeted)
            .animation(.easeOut(duration: 0.15), value: dropMode)
            .animation(.easeOut(duration: 0.12), value: isHovering)
    }

    private func resetState() {
        holdTask?.cancel()
        holdTask = nil
        clearHoverTask?.cancel()
        clearHoverTask = nil
        hoverStartTime = nil
        isInnerTargeted = false
        dropMode = .reorder
    }

    @ViewBuilder
    private var closeButton: some View {
        if isHovering, !isInnerTargeted, let onClose {
            Button(action: onClose) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18, weight: .medium))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Color.white, Color.black.opacity(0.6))
            }
            .buttonStyle(.plain)
            .padding(2)
            .help(closeHint)
            .transition(.opacity.combined(with: .scale(scale: 0.7)))
        }
    }

    @ViewBuilder
    private var targetBackground: some View {
        if isInnerTargeted {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(dropMode == .folder ? Color.accentColor : Color.primary.opacity(0.25), lineWidth: 2)
                .padding(-6)
        } else if isHovering {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.primary.opacity(0.10))
                .padding(-6)
        }
    }

    private func launch() {
        NSWorkspace.shared.open(app.url)
        WindowManager.shared.hide()
    }
}
