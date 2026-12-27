import Foundation
import AppKit

let app = NSApplication.shared

if CommandLine.arguments.contains("--dump-settings") {
    let s = Store.shared.settings
    print("rows=\(s.rows) cols=\(s.cols) icon=\(Int(s.iconSize)) hotCorner=\(s.hotCorner.rawValue) hotKey=\(s.hotKey?.display ?? "nil") launchAtLogin=\(s.launchAtLogin) display=\(s.displayMode.rawValue) language=\(s.language)")
    print("new: rememberPage=\(s.rememberLastPage) returnHome=\(s.returnHomeMinutes) f4=\(s.useF4) dock=\(s.showInDock) window=\(s.windowMode) glass=\(s.glassBackground)")
    exit(0)
} else if CommandLine.arguments.contains("--f4test") {
    let ok = HotKeyManager.shared.registerF4(true)
    print("F4 注册结果: \(ok ? "成功" : "失败")")
    exit(ok ? 0 : 1)
} else if CommandLine.arguments.contains("--sorttest") {
    let store = Store.shared
    var waited = 0.0
    while store.apps.isEmpty && waited < 20 {
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        waited += 0.2
    }
    let mode: Store.SortMode = CommandLine.arguments.contains("added") ? .added
        : (CommandLine.arguments.contains("recent") ? .recent : .name)
    let backup = store.sortApps(by: mode)
    print("已排序(\(mode.title))，备份 \(backup.lastPathComponent)")
    for i in 0..<min(12, store.capacity) {
        if case .app(let id)? = store.slot(atFlat: i) { print("  \(store.app(id)?.name ?? id)") }
        else { print("  —") }
    }
    exit(0)
} else if CommandLine.arguments.contains("--apply-classify") {
    // 一次性执行自动分类（会先自动备份原布局），供命令行触发
    let store = Store.shared
    var waited = 0.0
    while store.apps.isEmpty && waited < 20 {
        RunLoop.current.run(until: Date().addingTimeInterval(0.2))
        waited += 0.2
    }
    let backup = store.autoCategorize()
    print("已自动分类：文件夹 \(store.layout.folders.count) 个，页数 \(store.pageCount)，备份 \(backup.lastPathComponent)")
    exit(0)
} else if CommandLine.arguments.contains("--classify") {
    // 开发用：打印分类结果，用于检查规则质量
    let found = AppScanner.scan(extraPaths: Store.shared.settings.extraScanPaths)
    var groups: [AppCategory: [String]] = [:]
    for info in found {
        groups[AppClassifier.classify(info), default: []].append(info.name)
    }
    for category in AppCategory.allCases {
        guard let list = groups[category] else { continue }
        print("[\(category.rawValue)] \(list.count) 个")
        print("  " + list.sorted().joined(separator: ", "))
    }
    exit(0)
} else if let index = CommandLine.arguments.firstIndex(of: "--snapshot"),
   index + 1 < CommandLine.arguments.count {
    let path = CommandLine.arguments[index + 1]
    let search = CommandLine.arguments.firstIndex(of: "--search").map { CommandLine.arguments[$0 + 1] }
    let page = CommandLine.arguments.firstIndex(of: "--page").flatMap { Int(CommandLine.arguments[$0 + 1]) } ?? 0
    DebugSnapshot.run(path: path, search: search, page: page)
} else {
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
