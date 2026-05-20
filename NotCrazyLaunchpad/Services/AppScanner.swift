import AppKit
import Combine
import CoreServices
import Foundation

/// Сканирует системные папки на наличие .app-бандлов и публикует список.
/// Следит за изменениями (FSEvents) — новые/удалённые приложения подхватываются
/// автоматически, без перезапуска.
final class AppScanner: ObservableObject {
    @Published private(set) var apps: [AppItem] = []

    /// Где ищем приложения.
    private static let locations: [URL] = [
        URL(fileURLWithPath: "/Applications"),
        URL(fileURLWithPath: (NSHomeDirectory() as NSString).appendingPathComponent("Applications")),
        URL(fileURLWithPath: "/System/Applications"),
    ]

    private var stream: FSEventStreamRef?
    private var pendingRescan: DispatchWorkItem?

    init() {
        scan()
        startWatching()
    }

    deinit {
        stopWatching()
    }

    /// Пересканировать и опубликовать (присвоение — на главном потоке).
    func scan() {
        let result = Self.performScan()
        if Thread.isMainThread {
            self.apps = result
        } else {
            DispatchQueue.main.async { self.apps = result }
        }
    }

    // MARK: - Слежение за папками (FSEvents)

    private func startWatching() {
        stopWatching()

        var ctx = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        let callback: FSEventStreamCallback = { _, info, _, _, _, _ in
            guard let info else { return }
            let scanner = Unmanaged<AppScanner>.fromOpaque(info).takeUnretainedValue()
            scanner.scheduleRescan()
        }

        let paths = Self.locations.map(\.path) as CFArray
        let flags = UInt32(
            kFSEventStreamCreateFlagFileEvents
            | kFSEventStreamCreateFlagIgnoreSelf
            | kFSEventStreamCreateFlagUseCFTypes
        )

        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            callback,
            &ctx,
            paths,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.5, // latency — события коалесцируются
            flags
        ) else {
            NSLog("NCL>> AppScanner: FSEventStreamCreate failed")
            return
        }

        FSEventStreamSetDispatchQueue(stream, DispatchQueue.global(qos: .utility))
        FSEventStreamStart(stream)
        self.stream = stream
    }

    private func stopWatching() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    /// Дебаунс: события ФС идут пачками — ждём, пока «устаканится», потом скан.
    private func scheduleRescan() {
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.pendingRescan?.cancel()
            let work = DispatchWorkItem { [weak self] in self?.scan() }
            self.pendingRescan = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
        }
    }

    // MARK: - Сам скан

    /// Дедупликация по bundleID — если приложение есть в нескольких местах,
    /// берётся первое найденное (порядок: пользовательский /Applications → системные).
    private static func performScan() -> [AppItem] {
        let fm = FileManager.default
        var seen = Set<String>()
        var result: [AppItem] = []

        for location in locations {
            guard fm.fileExists(atPath: location.path) else { continue }

            // Рекурсивный обход, но без захода внутрь самих .app-пакетов.
            guard let enumerator = fm.enumerator(
                at: location,
                includingPropertiesForKeys: [.isApplicationKey, .isDirectoryKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { continue }

            for case let url as URL in enumerator {
                guard url.pathExtension == "app" else { continue }

                // Пропускаем helper-приложения (внутри других .app).
                let components = url.pathComponents
                if components.dropLast().contains(where: { $0.hasSuffix(".app") }) {
                    continue
                }

                guard let bundle = Bundle(url: url),
                      let bundleID = bundle.bundleIdentifier,
                      !bundleID.isEmpty else { continue }

                if seen.contains(bundleID) { continue }
                seen.insert(bundleID)

                let name = displayName(for: bundle, fallbackURL: url)
                let icon = NSWorkspace.shared.icon(forFile: url.path)
                icon.size = NSSize(width: 80, height: 80)

                result.append(AppItem(id: bundleID, name: name, url: url, icon: icon))
            }
        }

        result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return result
    }

    private static func displayName(for bundle: Bundle, fallbackURL: URL) -> String {
        let candidates: [Any?] = [
            bundle.localizedInfoDictionary?["CFBundleDisplayName"],
            bundle.infoDictionary?["CFBundleDisplayName"],
            bundle.localizedInfoDictionary?["CFBundleName"],
            bundle.infoDictionary?["CFBundleName"],
        ]
        for c in candidates {
            if let s = c as? String, !s.isEmpty { return s }
        }
        return fallbackURL.deletingPathExtension().lastPathComponent
    }
}
