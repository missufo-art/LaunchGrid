import Foundation
import AppKit

/// 独立于布局的元数据：自定义应用名、最近打开时间、首次发现时间。
/// 单独存 meta.json，避免改动 LayoutData / Settings 的 Codable 影响已有文件。
final class MetaStore: ObservableObject {
    static let shared = MetaStore()

    @Published private(set) var customNames: [String: String] = [:]
    @Published private(set) var lastOpened: [String: Double] = [:]
    @Published private(set) var firstSeen: [String: Double] = [:]

    private let url: URL

    private struct Payload: Codable {
        var customNames: [String: String] = [:]
        var lastOpened: [String: Double] = [:]
        var firstSeen: [String: Double] = [:]
    }

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        url = base.appendingPathComponent("LaunchGrid", isDirectory: true)
            .appendingPathComponent("meta.json")
        if let data = try? Data(contentsOf: url),
           let payload = try? JSONDecoder().decode(Payload.self, from: data) {
            customNames = payload.customNames
            lastOpened = payload.lastOpened
            firstSeen = payload.firstSeen
        }
    }

    private func save() {
        let payload = Payload(customNames: customNames, lastOpened: lastOpened, firstSeen: firstSeen)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: url, options: .atomic)
        }
    }

    // MARK: - 自定义名称

    func customName(for id: String) -> String? {
        guard let name = customNames[id]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty else { return nil }
        return name
    }

    func setCustomName(_ name: String?, for id: String) {
        let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if trimmed.isEmpty { customNames.removeValue(forKey: id) }
        else { customNames[id] = trimmed }
        save()
    }

    // MARK: - 使用记录

    func recordOpen(_ id: String) {
        lastOpened[id] = Date().timeIntervalSince1970
        save()
    }

    func recordSeen(_ ids: [String]) {
        let now = Date().timeIntervalSince1970
        var changed = false
        for id in ids where firstSeen[id] == nil {
            firstSeen[id] = now
            changed = true
        }
        if changed { save() }
    }

    func forget(_ id: String) {
        customNames.removeValue(forKey: id)
        lastOpened.removeValue(forKey: id)
        firstSeen.removeValue(forKey: id)
        save()
    }

    /// 添加时间：优先用首次扫描到的时间，其次用 .app 的创建时间。
    func addedDate(for app: AppInfo) -> Date {
        if let t = firstSeen[app.id] { return Date(timeIntervalSince1970: t) }
        let attrs = try? FileManager.default.attributesOfItem(atPath: app.path)
        if let d = attrs?[.creationDate] as? Date { return d }
        return Date.distantPast
    }

    func lastOpenedDate(for id: String) -> Date? {
        guard let t = lastOpened[id] else { return nil }
        return Date(timeIntervalSince1970: t)
    }
}
