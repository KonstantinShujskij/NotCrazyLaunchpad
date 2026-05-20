import AppKit
import SwiftUI

/// Borderless NSPanel, в которой живёт лаунчпад.
/// canBecomeKey=true чтобы TextField получал фокус.
private final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        WindowManager.shared.hide()
    }
}

/// Управляет показом/скрытием панели лаунчпада.
final class WindowManager {
    static let shared = WindowManager()

    private var panel: FloatingPanel?
    private var resignKeyObserver: NSObjectProtocol?
    private var escapeMonitor: Any?

    /// Размеры окна — близко к штатному окну "Приложения".
    // Ширина под сетку 7×114=798px + поля ≈13px с каждой стороны → 824px.
    // Окно более «ландшафтное» (шире и ниже), поля тугие — как в оригинале.
    private let panelSize = NSSize(width: 824, height: 590)

    private init() {}

    /// Создаёт окно при первом обращении.
    func setupIfNeeded() {
        guard panel == nil else { return }

        let panel = FloatingPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = false
        panel.isMovable = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        // Форсируем тёмный вид — оригинальное окно «Приложения» тёмное даже на
        // светлых обоях; заодно подписи иконок становятся белыми.
        panel.appearance = NSAppearance(named: .darkAqua)

        // Скруглённые углы.
        if let contentView = panel.contentView {
            contentView.wantsLayer = true
            contentView.layer?.cornerRadius = 22
            contentView.layer?.masksToBounds = true
        }

        let host = NSHostingView(rootView: LaunchpadView())
        host.autoresizingMask = [.width, .height]
        host.frame = panel.contentView?.bounds ?? .zero
        panel.contentView?.addSubview(host)

        // Скрытие при потере фокуса (клик вне окна, переключение на другое приложение).
        resignKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            self?.hide()
        }

        self.panel = panel
    }

    /// Показывает или скрывает панель.
    func toggle() {
        setupIfNeeded()
        guard let panel else { return }
        if panel.isVisible {
            hide()
        } else {
            show()
        }
    }

    func show() {
        setupIfNeeded()
        guard let panel else { return }
        positionAtScreenCenter(panel)
        installEscapeMonitorIfNeeded()
        // Активируем процесс, чтобы клавиатура попадала в нашу панель,
        // несмотря на LSUIElement=YES.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func hide() {
        removeEscapeMonitor()
        panel?.orderOut(nil)
    }

    // MARK: - Private

    private func positionAtScreenCenter(_ panel: NSPanel) {
        let screen = NSScreen.main ?? NSScreen.screens.first
        // Центрируем по ПОЛНОМУ экрану (а не visibleFrame): при доке слева и
        // меню-баре сверху visibleFrame смещал окно вправо-вниз. Оригинал стоит
        // ближе к геометрическому центру экрана — то есть выше и левее.
        guard let frame = screen?.frame else { return }
        let size = panel.frame.size
        let origin = NSPoint(
            x: frame.midX - size.width / 2,
            y: frame.midY - size.height / 2
        )
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    /// Дополнительный страховочный монитор Escape — на случай, если cancelOperation
    /// не доходит до окна из-за SwiftUI-цепочки респондеров.
    private func installEscapeMonitorIfNeeded() {
        guard escapeMonitor == nil else { return }
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                self?.hide()
                return nil
            }
            return event
        }
    }

    private func removeEscapeMonitor() {
        if let monitor = escapeMonitor {
            NSEvent.removeMonitor(monitor)
            escapeMonitor = nil
        }
    }
}
