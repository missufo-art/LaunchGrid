import Foundation
import AppKit

/// 彻底卸载：把 App 本体与它的关联数据一起移到废纸篓（只走系统废纸篓，不做物理删除）。
enum AppUninstaller {

    /// 收集 App 本体 + 常见关联数据（只返回真实存在的路径）。
    static func relatedPaths(for app: AppInfo) -> [URL] {
        let fm = FileManager.default
        let home = NSHomeDirectory()
        let id = app.id
        var candidates: [String] = [
            app.path,
            "\(home)/Library/Application Support/\(id)",
            "\(home)/Library/Preferences/\(id).plist",
            "\(home)/Library/Containers/\(id)",
            "\(home)/Library/Caches/\(id)",
            "\(home)/Library/Logs/\(id)",
            "\(home)/Library/Saved Application State/\(id).savedState",
            "\(home)/Library/Application Support/CrashReporter/\(app.name)"
        ]
        // LaunchAgents / Preferences 里以 bundle id 开头的条目
        for dir in ["\(home)/Library/LaunchAgents", "\(home)/Library/Preferences"] {
            if let items = try? fm.contentsOfDirectory(atPath: dir) {
                candidates += items.filter { $0.hasPrefix(id) }.map { "\(dir)/\($0)" }
            }
        }
        var seen = Set<String>()
        var result: [URL] = []
        for path in candidates where fm.fileExists(atPath: path) {
            let std = (path as NSString).standardizingPath
            guard !seen.contains(std) else { continue }
            seen.insert(std)
            result.append(URL(fileURLWithPath: std))
        }
        return result
    }

    /// 弹出确认框，用户明确确认后才移到废纸篓。
    static func confirmAndUninstall(app: AppInfo, completion: @escaping (Bool) -> Void) {
        let urls = relatedPaths(for: app)
        guard !urls.isEmpty else { completion(false); return }

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L10n.t("uninstall.title")
        alert.informativeText = L10n.t("uninstall.desc")
        let list = urls.map { "• \($0.path)" }.joined(separator: "\n")
        alert.accessoryView = NSTextField(wrappingLabelWithString: list)
        alert.accessoryView?.frame = NSRect(x: 0, y: 0, width: 460, height: min(220, CGFloat(urls.count) * 18 + 16))
        alert.addButton(withTitle: L10n.t("uninstall.confirm"))
        alert.addButton(withTitle: L10n.t("uninstall.cancel"))

        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { completion(false); return }

        NSWorkspace.shared.recycle(urls) { _, error in
            DispatchQueue.main.async { completion(error == nil) }
        }
    }
}
