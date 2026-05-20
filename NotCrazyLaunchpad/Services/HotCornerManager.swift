import AppKit

/// Угол экрана для активного угла.
enum ScreenCorner: String, CaseIterable {
    case none, topLeft, topRight, bottomLeft, bottomRight

    var localizationKey: String {
        switch self {
        case .none:        return "corner.none"
        case .topLeft:     return "corner.topLeft"
        case .topRight:    return "corner.topRight"
        case .bottomLeft:  return "corner.bottomLeft"
        case .bottomRight: return "corner.bottomRight"
        }
    }
}

/// «Активный угол»: когда курсор попадает в выбранный угол экрана — вызывает onTrigger.
/// Реализовано опросом позиции курсора по таймеру (надёжнее глобальных мониторов
/// и не требует прав Accessibility).
final class HotCornerManager {
    static let shared = HotCornerManager()

    private static let defaultsKey = "hotCorner"
    /// Насколько близко к углу (px) должен подойти курсор.
    private let threshold: CGFloat = 3
    private var timer: Timer?
    /// Срабатывает один раз на «вход» в угол — пока не выйдем, повторно не триггерим.
    private var armed = true

    /// Что делать при попадании в угол (показать лаунчпад).
    var onTrigger: (() -> Void)?

    /// Выбранный угол. Сохраняется в UserDefaults.
    var corner: ScreenCorner {
        didSet {
            UserDefaults.standard.set(corner.rawValue, forKey: Self.defaultsKey)
            updateRunning()
        }
    }

    private init() {
        let raw = UserDefaults.standard.string(forKey: Self.defaultsKey)
        corner = raw.flatMap(ScreenCorner.init(rawValue:)) ?? .none
    }

    /// Запускает слежение (если угол выбран).
    func start() {
        updateRunning()
    }

    private func updateRunning() {
        if corner == .none {
            timer?.invalidate()
            timer = nil
            return
        }
        guard timer == nil else { return }
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.check()
        }
        // .common — чтобы таймер тикал и во время трекинга меню/скролла.
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func check() {
        let loc = NSEvent.mouseLocation // глобальные координаты, origin снизу-слева
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(loc, $0.frame, false) })
            ?? NSScreen.main else { return }
        let f = screen.frame

        let inCorner: Bool
        switch corner {
        case .none:        inCorner = false
        case .topLeft:     inCorner = loc.x <= f.minX + threshold && loc.y >= f.maxY - threshold
        case .topRight:    inCorner = loc.x >= f.maxX - threshold && loc.y >= f.maxY - threshold
        case .bottomLeft:  inCorner = loc.x <= f.minX + threshold && loc.y <= f.minY + threshold
        case .bottomRight: inCorner = loc.x >= f.maxX - threshold && loc.y <= f.minY + threshold
        }

        if inCorner {
            if armed {
                armed = false
                onTrigger?()
            }
        } else {
            armed = true
        }
    }
}
