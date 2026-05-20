import AppKit
import Combine
import Foundation

/// Сканирует системные папки на наличие .app-бандлов и публикует список.
final class AppScanner: ObservableObject {
    @Published private(set) var apps: [AppItem] = []

    init() {
        scan()
    }

    /// Сканирует /Applications, /System/Applications и ~/Applications.
    /// Дедупликация по bundleID — если приложение есть в нескольких местах,
    /// берётся первое найденное (порядок: пользовательский /Applications → системные).
    func scan() {
        let locations: [URL] = [
            URL(fileURLWithPath: "/Applications"),
            URL(fileURLWithPath: (NSHomeDirectory() as NSString).appendingPathComponent("Applications")),
            URL(fileURLWithPath: "/System/Applications"),
        ]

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
                // skipsPackageDescendants должен это сделать, но на всякий случай.
                let components = url.pathComponents
                if components.dropLast().contains(where: { $0.hasSuffix(".app") }) {
                    continue
                }

                guard let bundle = Bundle(url: url),
                      let bundleID = bundle.bundleIdentifier,
                      !bundleID.isEmpty else { continue }

                if seen.contains(bundleID) { continue }
                seen.insert(bundleID)

                let name = Self.displayName(for: bundle, fallbackURL: url)
                let icon = NSWorkspace.shared.icon(forFile: url.path)
                icon.size = NSSize(width: 80, height: 80)

                result.append(AppItem(id: bundleID, name: name, url: url, icon: icon))
            }
        }

        result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        self.apps = result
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
