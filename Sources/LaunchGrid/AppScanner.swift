import Foundation
import AppKit

enum AppScanner {
    static let defaultPaths: [String] = [
        "/Applications",
        "/Applications/Utilities",
        "/System/Applications",
        "/System/Applications/Utilities",
        "/System/Library/CoreServices/Applications",
        NSHomeDirectory() + "/Applications"
    ]

    static func scan(extraPaths: [String]) -> [AppInfo] {
        let fm = FileManager.default
        var result: [String: AppInfo] = [:]
        let selfID = Bundle.main.bundleIdentifier ?? "com.vincent.launchgrid"

        for root in defaultPaths + extraPaths {
            guard fm.fileExists(atPath: root) else { continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: root, isDirectory: &isDir), isDir.boolValue else {
                // a single .app path
                if root.hasSuffix(".app"), let info = appInfo(at: root) { merge(&result, info, selfID) }
                continue
            }
            scanDirectory(root, depth: 0, maxDepth: 2, into: &result, selfID: selfID)
        }
        return Array(result.values).sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    private static func scanDirectory(_ dir: String, depth: Int, maxDepth: Int,
                                      into result: inout [String: AppInfo], selfID: String) {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(atPath: dir) else { return }
        for entry in entries.sorted() {
            if entry.hasPrefix(".") { continue }
            let full = (dir as NSString).appendingPathComponent(entry)
            if entry.hasSuffix(".app") {
                if let info = appInfo(at: full) { merge(&result, info, selfID) }
                continue
            }
            var isDir: ObjCBool = false
            guard depth < maxDepth,
                  fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue,
                  !full.hasSuffix(".app/Contents") else { continue }
            // skip bundle internals
            if entry == "Contents" || entry == "Frameworks" || entry == "Resources" { continue }
            scanDirectory(full, depth: depth + 1, maxDepth: maxDepth, into: &result, selfID: selfID)
        }
    }

    private static func merge(_ result: inout [String: AppInfo], _ info: AppInfo, _ selfID: String) {
        if info.id == selfID { return }
        if let existing = result[info.id] {
            // prefer non-system copies
            let existingIsSystem = existing.path.hasPrefix("/System")
            let newIsSystem = info.path.hasPrefix("/System")
            if existingIsSystem && !newIsSystem { result[info.id] = info }
        } else {
            result[info.id] = info
        }
    }

    private static func appInfo(at path: String) -> AppInfo? {
        let url = URL(fileURLWithPath: path)
        guard let bundle = Bundle(url: url) else {
            // fallback for broken bundles
            let name = url.deletingPathExtension().lastPathComponent
            return AppInfo(id: path, name: name, path: path,
                           searchKey: name.lgNormalized, initials: name.lgInitials)
        }
        let info = bundle.infoDictionary ?? [:]
        if let bgOnly = info["LSBackgroundOnly"] as? Bool, bgOnly { return nil }
        let original = (info["CFBundleDisplayName"] as? String)
            ?? (info["CFBundleName"] as? String)
            ?? url.deletingPathExtension().lastPathComponent
        let id = (info["CFBundleIdentifier"] as? String) ?? path

        // 优先使用中文本地化名称；找不到（或本地化名仍是英文）就退回「文件名带中文」的情况（与访达显示一致）
        let fileStem = url.deletingPathExtension().lastPathComponent
        var localized = chineseName(bundle: bundle)
        if localized == nil || (!containsHan(localized!) && containsHan(fileStem)) {
            if containsHan(fileStem) { localized = fileStem }
        }
        let display = (localized?.isEmpty == false) ? localized! : original
        let alias = (display == original) ? "" : original

        return AppInfo(id: id, name: display, path: path,
                       searchKey: display.lgNormalized, initials: display.lgInitials,
                       alias: alias)
    }

    // MARK: - Chinese localized name

    /// 简体中文优先，其次繁体。
    private static let zhLocales = ["zh-Hans", "zh_CN", "zh-Hans_CN", "zh_Hans", "zh-CN", "zh",
                                    "zh-Hant", "zh_TW", "zh_HK", "zh-TW", "zh-HK"]

    private static func containsHan(_ text: String) -> Bool {
        text.unicodeScalars.contains { (0x4E00...0x9FFF).contains($0.value) || (0x3400...0x4DBF).contains($0.value) }
    }

    /// 读取 App 的中文名。覆盖两种打包方式：
    /// 1) macOS 26/27 系统 App 用的 `InfoPlist.loctable`（二进制 plist，按语言分键）
    /// 2) 传统的 `zh-Hans.lproj/InfoPlist.strings`
    static func chineseName(bundle: Bundle) -> String? {
        let res = bundle.resourceURL
            ?? URL(fileURLWithPath: bundle.bundlePath).appendingPathComponent("Contents/Resources")

        let loctable = res.appendingPathComponent("InfoPlist.loctable")
        if let dict = NSDictionary(contentsOf: loctable) as? [String: [String: Any]] {
            for loc in zhLocales {
                if let entry = dict[loc], let n = pick(entry) { return n }
            }
        }

        for loc in zhLocales {
            let p = res.appendingPathComponent("\(loc).lproj/InfoPlist.strings")
            guard FileManager.default.fileExists(atPath: p.path) else { continue }
            if let dict = NSDictionary(contentsOf: p) as? [String: Any], let n = pick(dict) { return n }
        }
        return nil
    }

    private static func pick(_ dict: [String: Any]) -> String? {
        for key in ["CFBundleDisplayName", "CFBundleName"] {
            guard let raw = dict[key] as? String else { continue }
            let name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            // 跳过占位符（如 "%@"、"$(PRODUCT_NAME)"）和空值
            if name.isEmpty || name.contains("%") || name.contains("$(") { continue }
            return name
        }
        return nil
    }
}

// MARK: - Icon cache

final class IconCache {
    static let shared = IconCache()
    private let cache = NSCache<NSString, NSImage>()

    func icon(for path: String) -> NSImage {
        let key = path as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let icon = NSWorkspace.shared.icon(forFile: path)
        cache.setObject(icon, forKey: key)
        return icon
    }
}
