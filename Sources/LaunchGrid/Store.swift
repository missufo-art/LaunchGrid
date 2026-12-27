import Foundation
import AppKit

final class Store: ObservableObject {
    static let shared = Store()

    @Published var settings: Settings {
        didSet {
            saveSettings()
            if oldValue.rows != settings.rows || oldValue.cols != settings.cols
                || oldValue.compactPages != settings.compactPages {
                fixIntegrity()
            }
            if oldValue.hotKey != settings.hotKey { HotKeyManager.shared.register(settings.hotKey) }
            if oldValue.hotCorner != settings.hotCorner { HotCornerMonitor.shared.configure(settings.hotCorner) }
            if oldValue.showInMenuBar != settings.showInMenuBar { AppDelegate.shared?.updateStatusItem() }
            if oldValue.pinchToOpen != settings.pinchToOpen { AppDelegate.shared?.updatePinchMonitor() }
            if oldValue.useF4 != settings.useF4 { HotKeyManager.shared.registerF4(settings.useF4) }
            if oldValue.showInDock != settings.showInDock { AppDelegate.shared?.updateDockIcon() }
        }
    }

    @Published var layout: LayoutData {
        didSet { saveLayout() }
    }

    @Published private(set) var apps: [String: AppInfo] = [:]
    @Published private(set) var backups: [URL] = []
    @Published private(set) var lastAutoBackup: URL?

    let supportDir: URL
    private let layoutURL: URL
    private let settingsURL: URL
    private let backupDir: URL
    private var lastScan = Date.distantPast

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        supportDir = base.appendingPathComponent("LaunchGrid", isDirectory: true)
        layoutURL = supportDir.appendingPathComponent("layout.json")
        settingsURL = supportDir.appendingPathComponent("settings.json")
        backupDir = supportDir.appendingPathComponent("Backups", isDirectory: true)
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        try? FileManager.default.createDirectory(at: backupDir, withIntermediateDirectories: true)

        let decoder = JSONDecoder()
        if let data = try? Data(contentsOf: settingsURL),
           let decoded = try? decoder.decode(Settings.self, from: data) {
            settings = decoded
        } else {
            settings = Settings()
        }

        if let data = try? Data(contentsOf: layoutURL),
           let decoded = try? decoder.decode(LayoutData.self, from: data) {
            layout = decoded
        } else {
            layout = LayoutData()
        }

        refreshApps(force: true)
        refreshBackups()
    }

    // MARK: - Persistence

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            try? data.write(to: settingsURL, options: .atomic)
        }
    }

    private func saveLayout() {
        if let data = try? JSONEncoder().encode(layout) {
            try? data.write(to: layoutURL, options: .atomic)
        }
    }

    // MARK: - Apps

    func refreshApps(force: Bool = false) {
        if !force && Date().timeIntervalSince(lastScan) < 5 { return }
        lastScan = Date()
        let extra = settings.extraScanPaths
        DispatchQueue.global(qos: .userInitiated).async {
            let found = AppScanner.scan(extraPaths: extra)
            DispatchQueue.main.async {
                var dict: [String: AppInfo] = [:]
                for app in found { dict[app.id] = app }
                // 应用用户自定义名称
                for (id, var info) in dict {
                    if let custom = MetaStore.shared.customName(for: id) {
                        info.alias = info.name
                        info.name = custom
                        info.searchKey = custom.lgNormalized
                        info.initials = custom.lgInitials
                        dict[id] = info
                    }
                }
                MetaStore.shared.recordSeen(Array(dict.keys))
                self.apps = dict
                self.fixIntegrity()
            }
        }
    }

    var visibleAppCount: Int {
        apps.keys.filter { !layout.hidden.contains($0) }.count
    }

    func app(_ id: String) -> AppInfo? { apps[id] }

    func search(_ query: String) -> [AppInfo] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return [] }
        let q = trimmed.lgNormalized
        let lower = trimmed.lowercased()
        var scored: [(AppInfo, Int)] = []
        for app in apps.values where !layout.hidden.contains(app.id) {
            var score = 0
            if app.searchKey.hasPrefix(q) { score = 100 }
            else if app.name.lowercased().hasPrefix(lower) { score = 90 }
            else if app.searchKey.contains(q) { score = 70 }
            else if app.initials.hasPrefix(q) { score = 60 }
            else if app.name.lowercased().contains(lower) { score = 40 }
            else if !app.alias.isEmpty {
                // 中文名展示时，英文原名依然可搜
                let a = app.alias.lowercased()
                let ak = app.alias.lgNormalized
                let ai = app.alias.lgInitials
                if a.hasPrefix(lower) { score = 55 }
                else if ak.contains(q) { score = 45 }
                else if ai.hasPrefix(q) { score = 35 }
                else if a.contains(lower) { score = 30 }
            }
            if score > 0 { scored.append((app, score)) }
        }
        return scored.sorted {
            $0.1 == $1.1 ? $0.0.name.lowercased() < $1.0.name.lowercased() : $0.1 > $1.1
        }.map { $0.0 }
    }

    // MARK: - Grid math

    var capacity: Int { max(1, settings.rows * settings.cols) }
    var pageCount: Int { max(1, layout.pages.count) }

    func slot(atFlat flat: Int) -> Slot? {
        let cap = capacity
        let p = flat / cap, i = flat % cap
        guard p >= 0, p < layout.pages.count else { return nil }
        let page = layout.pages[p]
        guard i >= 0, i < page.count else { return nil }
        return page[i]
    }

    private func setSlot(_ slot: Slot?, atFlat flat: Int) {
        let cap = capacity
        let p = flat / cap, i = flat % cap
        guard p >= 0, p < layout.pages.count else { return }
        layout.pages[p][i] = slot
    }

    private func emptyPage() -> [Slot?] { Array(repeating: nil, count: capacity) }

    private func firstEmptyCell(_ pages: [[Slot?]]) -> (Int, Int)? {
        for (p, page) in pages.enumerated() {
            if let i = page.firstIndex(where: { $0 == nil }) { return (p, i) }
        }
        return nil
    }

    private func rechunk(_ pages: [[Slot?]]) -> [[Slot?]] {
        let cap = capacity
        var flat: [Slot?] = []
        for page in pages { flat.append(contentsOf: page) }
        if flat.isEmpty { return [emptyPage()] }
        var out: [[Slot?]] = []
        var index = 0
        while index < flat.count {
            var page = Array(flat[index..<min(index + cap, flat.count)])
            if page.count < cap { page.append(contentsOf: Array(repeating: nil, count: cap - page.count)) }
            out.append(page)
            index += cap
        }
        return out
    }

    private func pack(_ pages: [[Slot?]]) -> [[Slot?]] {
        let cap = capacity
        var flat: [Slot?] = []
        for page in pages { flat.append(contentsOf: page.compactMap { $0 }) }
        if flat.isEmpty { return [emptyPage()] }
        var out: [[Slot?]] = []
        var index = 0
        while index < flat.count {
            var page = Array(flat[index..<min(index + cap, flat.count)])
            if page.count < cap { page.append(contentsOf: Array(repeating: nil, count: cap - page.count)) }
            out.append(page)
            index += cap
        }
        return out
    }

    func compactNow() {
        layout.pages = pack(layout.pages)
    }

    // MARK: - Integrity

    func fixIntegrity() {
        let cap = capacity
        var folders = layout.folders
        var usedApps = Set<String>()

        // clean folders
        for (fid, folder) in folders {
            var seen = Set<String>()
            let items = folder.items.filter { id in
                guard apps[id] != nil, !layout.hidden.contains(id), !seen.contains(id) else { return false }
                seen.insert(id)
                return true
            }
            if items.isEmpty { folders.removeValue(forKey: fid) }
            else { folders[fid]?.items = items }
        }
        for folder in folders.values { usedApps.formUnion(folder.items) }

        // clean slots
        var pages: [[Slot?]] = layout.pages.map { page in
            var out: [Slot?] = []
            for slot in page {
                switch slot {
                case .none:
                    out.append(nil)
                case .app(let id):
                    if apps[id] != nil, !layout.hidden.contains(id), !usedApps.contains(id) {
                        usedApps.insert(id)
                        out.append(slot)
                    } else {
                        out.append(nil)
                    }
                case .folder(let fid):
                    out.append(folders[fid] != nil ? slot : nil)
                }
            }
            return out
        }

        pages = rechunk(pages)
        if pages.isEmpty { pages = [emptyPage()] }

        // place newly discovered apps
        let newApps = apps.keys
            .filter { !usedApps.contains($0) && !layout.hidden.contains($0) }
            .sorted { (apps[$0]?.name.lowercased() ?? "") < (apps[$1]?.name.lowercased() ?? "") }
        for id in newApps {
            if let pos = firstEmptyCell(pages) {
                pages[pos.0][pos.1] = .app(id)
            } else {
                var page = emptyPage()
                page[0] = .app(id)
                pages.append(page)
            }
        }

        if settings.compactPages { pages = pack(pages) }

        var newLayout = layout
        newLayout.pages = pages
        newLayout.folders = folders
        newLayout.hidden = layout.hidden.filter { apps[$0] != nil }
        layout = newLayout
        _ = cap
    }

    // MARK: - Mutations

    /// Move / swap / combine. `combine` = dwell-triggered folder creation.
    func drop(_ source: DragSource, onFlat target: Int, combine: Bool) {
        guard target >= 0, target < layout.pages.count * capacity else { return }

        switch source {
        case .grid(let src):
            guard src != target else { return }
            guard let srcSlot = slot(atFlat: src) else { return }
            let dstSlot = slot(atFlat: target)

            switch (srcSlot, dstSlot) {
            case (.app(let sid), .app(let did)):
                if combine {
                    let fid = UUID().uuidString
                    layout.folders[fid] = Folder(id: fid, name: L10n.t("folder.untitled"), items: [did, sid])
                    setSlot(nil, atFlat: src)
                    setSlot(.folder(fid), atFlat: target)
                } else {
                    setSlot(dstSlot, atFlat: src)
                    setSlot(srcSlot, atFlat: target)
                }
            case (.app(let sid), .folder(let fid)):
                layout.folders[fid]?.items.append(sid)
                setSlot(nil, atFlat: src)
            case (_, .none):
                setSlot(nil, atFlat: src)
                setSlot(srcSlot, atFlat: target)
            case (_, .folder):
                // folder dropped onto folder: swap
                setSlot(dstSlot, atFlat: src)
                setSlot(srcSlot, atFlat: target)
            case (.folder(let sFolder), .app):
                // folder onto app: swap
                setSlot(dstSlot, atFlat: src)
                setSlot(srcSlot, atFlat: target)
                _ = sFolder
            }
        case .folder(let fid, let appId):
            guard var folder = layout.folders[fid], folder.items.contains(appId) else { return }
            folder.items.removeAll { $0 == appId }
            layout.folders[fid] = folder
            if folder.items.isEmpty { dissolveFolderKeepingApps(fid) }
            // place the app at target if empty, otherwise first empty cell
            if slot(atFlat: target) == nil {
                setSlot(.app(appId), atFlat: target)
            } else if let pos = firstEmptyCell(layout.pages) {
                layout.pages[pos.0][pos.1] = .app(appId)
            } else {
                var page = emptyPage()
                page[0] = .app(appId)
                layout.pages.append(page)
            }
        }
        fixIntegrity()
    }

    /// Remove an app dragged out of a folder to nowhere.
    func removeFromFolder(folderId: String, appId: String, placeOnPage page: Int) {
        guard var folder = layout.folders[folderId], folder.items.contains(appId) else { return }
        folder.items.removeAll { $0 == appId }
        layout.folders[folderId] = folder
        if folder.items.isEmpty { dissolveFolderKeepingApps(folderId) }
        let pages = layout.pages
        let range = min(max(page, 0), pages.count - 1)
        if let i = pages[range].firstIndex(where: { $0 == nil }) {
            layout.pages[range][i] = .app(appId)
        } else if let pos = firstEmptyCell(layout.pages) {
            layout.pages[pos.0][pos.1] = .app(appId)
        } else {
            var newPage = emptyPage()
            newPage[0] = .app(appId)
            layout.pages.append(newPage)
        }
        fixIntegrity()
    }

    private func dissolveFolderKeepingApps(_ fid: String) {
        guard let folder = layout.folders[fid] else { return }
        layout.folders.removeValue(forKey: fid)
        let cap = capacity
        for (p, page) in layout.pages.enumerated() {
            for (i, slot) in page.enumerated() {
                if slot == .folder(fid) {
                    var items = folder.items
                    var index = p * cap + i
                    while let first = items.first {
                        setSlot(.app(first), atFlat: index)
                        items.removeFirst()
                        index += 1
                        if index % cap == 0 { break }
                    }
                    break
                }
            }
        }
    }

    func hide(_ appId: String) {
        guard !layout.hidden.contains(appId) else { return }
        layout.hidden.append(appId)
        for (fid, folder) in layout.folders {
            layout.folders[fid]?.items = folder.items.filter { $0 != appId }
        }
        fixIntegrity()
    }

    func unhide(_ appId: String) {
        layout.hidden.removeAll { $0 == appId }
        fixIntegrity()
    }

    func rename(folderId: String, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        layout.folders[folderId]?.name = trimmed.isEmpty ? L10n.t("folder.untitled") : trimmed
    }

    func dissolve(folderId: String) {
        dissolveFolderKeepingApps(folderId)
        fixIntegrity()
    }

    func resetLayout() {
        layout.folders = [:]
        layout.pages = []
        let cap = capacity
        let visible = apps.keys.filter { !layout.hidden.contains($0) }
            .sorted { (apps[$0]?.name.lowercased() ?? "") < (apps[$1]?.name.lowercased() ?? "") }
        var pages: [[Slot?]] = []
        var current: [Slot?] = []
        for id in visible {
            current.append(.app(id))
            if current.count == cap { pages.append(current); current = [] }
        }
        if !current.isEmpty {
            current.append(contentsOf: Array(repeating: nil, count: cap - current.count))
            pages.append(current)
        }
        layout.pages = pages.isEmpty ? [emptyPage()] : pages
        fixIntegrity()
    }

    // MARK: - Backups

    func refreshBackups() {
        let files = (try? FileManager.default.contentsOfDirectory(at: backupDir, includingPropertiesForKeys: nil)) ?? []
        backups = files.filter { $0.pathExtension == "json" }.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    @discardableResult
    func backup() -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let url = backupDir.appendingPathComponent("layout-\(formatter.string(from: Date())).json")
        if let data = try? JSONEncoder().encode(layout) {
            try? data.write(to: url, options: .atomic)
        }
        refreshBackups()
        return url
    }

    func restore(from url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(LayoutData.self, from: data) else { return false }
        layout = decoded
        fixIntegrity()
        return true
    }

    func deleteBackup(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
        refreshBackups()
    }

    // MARK: - Auto classify

    /// 按类别生成文件夹并置于最前面，其余 App 按名称排在后面。会自动先备份原布局，返回备份地址以便撤销。
    @discardableResult
    func autoCategorize(minFolderSize: Int = 2) -> URL {
        let backupURL = backup()
        let hidden = Set(layout.hidden)
        let visible = apps.values.filter { !hidden.contains($0.id) }

        var groups: [AppCategory: [AppInfo]] = [:]
        for app in visible {
            groups[AppClassifier.classify(app), default: []].append(app)
        }

        var newFolders: [String: Folder] = [:]
        var folderSlots: [Slot] = []
        var leftovers: [AppInfo] = []

        for category in AppCategory.allCases {
            guard let list = groups[category], !list.isEmpty else { continue }
            let sorted = list.sorted { $0.name.lowercased() < $1.name.lowercased() }
            if category != .other && sorted.count >= minFolderSize {
                let fid = UUID().uuidString
                newFolders[fid] = Folder(id: fid, name: category.displayName, items: sorted.map { $0.id })
                folderSlots.append(.folder(fid))
            } else {
                leftovers.append(contentsOf: sorted)
            }
        }

        leftovers.sort { $0.name.lowercased() < $1.name.lowercased() }
        let all: [Slot] = folderSlots + leftovers.map { .app($0.id) }

        let cap = capacity
        var pages: [[Slot?]] = []
        var index = 0
        while index < all.count {
            var page: [Slot?] = Array(all[index..<min(index + cap, all.count)])
            if page.count < cap { page.append(contentsOf: Array(repeating: nil, count: cap - page.count)) }
            pages.append(page)
            index += cap
        }
        if pages.isEmpty { pages = [Array(repeating: nil, count: cap)] }

        var newLayout = LayoutData()
        newLayout.pages = pages
        newLayout.folders = newFolders
        newLayout.hidden = layout.hidden
        layout = newLayout
        lastAutoBackup = backupURL
        fixIntegrity()
        return backupURL
    }

    func undoAutoClassify() -> Bool {
        guard let url = lastAutoBackup else { return false }
        let ok = restore(from: url)
        if ok { lastAutoBackup = nil }
        return ok
    }

    // MARK: - Launching

    func launch(_ appId: String) -> Bool {
        guard let info = apps[appId] else { return false }
        let url = URL(fileURLWithPath: info.path)
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, _ in }
        MetaStore.shared.recordOpen(appId)
        return true
    }

    func revealInFinder(_ appId: String) {
        guard let info = apps[appId] else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: info.path)])
    }

    // MARK: - 重命名 / 卸载

    /// 给 App 起一个自定义显示名（传 nil 恢复原名）。
    func renameApp(_ appId: String, to name: String?) {
        guard var info = apps[appId] else { return }
        MetaStore.shared.setCustomName(name, for: appId)
        let original = info.alias.isEmpty ? info.name : info.alias
        if let custom = MetaStore.shared.customName(for: appId) {
            info.alias = original
            info.name = custom
        } else {
            info.name = original
            info.alias = ""
        }
        info.searchKey = info.name.lgNormalized
        info.initials = info.name.lgInitials
        var dict = apps
        dict[appId] = info
        apps = dict
    }

    /// 卸载后从布局里彻底移除。
    func forgetApp(_ appId: String) {
        MetaStore.shared.forget(appId)
        layout.hidden.removeAll { $0 == appId }
        for (fid, folder) in layout.folders {
            layout.folders[fid]?.items = folder.items.filter { $0 != appId }
        }
        for (p, page) in layout.pages.enumerated() {
            for (i, slot) in page.enumerated() where slot == .app(appId) {
                layout.pages[p][i] = nil
            }
        }
        var dict = apps
        dict.removeValue(forKey: appId)
        apps = dict
        fixIntegrity()
        refreshApps(force: true)
    }

    // MARK: - 排序

    enum SortMode {
        case name, added, recent

        var title: String {
            switch self {
            case .name: return L10n.t("sort.name")
            case .added: return L10n.t("sort.added")
            case .recent: return L10n.t("sort.recent")
            }
        }
    }

    /// 只重排顶层的 App 图标，文件夹保持原位。会自动先备份布局。
    @discardableResult
    func sortApps(by mode: SortMode) -> URL {
        let backupURL = backup()
        var positions: [(Int, Int)] = []
        var ids: [String] = []
        for (p, page) in layout.pages.enumerated() {
            for (i, slot) in page.enumerated() {
                if case .app(let id) = slot {
                    positions.append((p, i))
                    ids.append(id)
                }
            }
        }
        guard !ids.isEmpty else { return backupURL }

        let sorted: [String]
        switch mode {
        case .name:
            sorted = ids.sorted { a, b in
                let na = apps[a]?.name ?? a
                let nb = apps[b]?.name ?? b
                return na.localizedStandardCompare(nb) == .orderedAscending
            }
        case .added:
            sorted = ids.sorted { a, b in
                guard let ia = apps[a], let ib = apps[b] else { return a < b }
                return MetaStore.shared.addedDate(for: ia) < MetaStore.shared.addedDate(for: ib)
            }
        case .recent:
            sorted = ids.sorted { a, b in
                let da = MetaStore.shared.lastOpenedDate(for: a) ?? .distantPast
                let db = MetaStore.shared.lastOpenedDate(for: b) ?? .distantPast
                if da == db { return (apps[a]?.name ?? a) < (apps[b]?.name ?? b) }
                return da > db
            }
        }

        for (index, pos) in positions.enumerated() {
            layout.pages[pos.0][pos.1] = .app(sorted[index])
        }
        fixIntegrity()
        return backupURL
    }
}
