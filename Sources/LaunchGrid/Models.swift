import Foundation
import AppKit

// MARK: - App

struct AppInfo: Identifiable, Hashable {
    let id: String          // bundle id, fallback to path
    var name: String        // 展示名：优先中文本地化名
    var path: String
    var searchKey: String   // normalized name
    var initials: String    // pinyin / word initials
    var alias: String = ""  // 原始（英文）名，用于搜索与分类兜底；与 name 相同时为空
}

// MARK: - Layout

enum Slot: Codable, Hashable {
    case app(String)
    case folder(String)
}

struct Folder: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var items: [String]
}

struct LayoutData: Codable {
    var pages: [[Slot?]] = []
    var folders: [String: Folder] = [:]
    var hidden: [String] = []
}

// MARK: - Settings

enum DisplayMode: String, Codable, CaseIterable {
    case main, dock, cursor, active
}

enum HotCorner: String, Codable, CaseIterable {
    case none, topLeft, topRight, bottomLeft, bottomRight
}

enum TextColorMode: String, Codable, CaseIterable {
    case auto, light, dark
}

struct KeyCombo: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32   // Carbon modifier mask

    var display: String {
        var s = ""
        if modifiers & 4096 != 0 { s += "⌃" }
        if modifiers & 512 != 0 { s += "⇧" }
        if modifiers & 2048 != 0 { s += "⌥" }
        if modifiers & 256 != 0 { s += "⌘" }
        s += KeyCombo.keyName(keyCode)
        return s
    }

    static func keyName(_ code: UInt32) -> String {
        let map: [UInt32: String] = [
            49: "Space", 36: "Return", 76: "Enter", 48: "Tab", 53: "Esc",
            123: "←", 124: "→", 125: "↓", 126: "↑",
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V",
            11: "B", 12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T",
            18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9", 26: "7",
            27: "-", 28: "8", 29: "0", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
            37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/",
            45: "N", 46: "M", 47: ".", 50: "`"
        ]
        return map[code] ?? "Key\(code)"
    }

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var m: UInt32 = 0
        if flags.contains(.control) { m |= 4096 }
        if flags.contains(.shift) { m |= 512 }
        if flags.contains(.option) { m |= 2048 }
        if flags.contains(.command) { m |= 256 }
        return m
    }
}

struct Settings: Codable {
    var rows: Int = 5
    var cols: Int = 8
    var iconSize: Double = 84
    var compactPages: Bool = true
    var backgroundPath: String? = nil
    var blurRadius: Double = 45
    var textColorMode: TextColorMode = .auto
    var hideDock: Bool = true
    var hideSettingsButton: Bool = false
    var displayMode: DisplayMode = .main
    var hotCorner: HotCorner = .none
    var hotKey: KeyCombo? = KeyCombo(keyCode: 49, modifiers: 2048)   // ⌥Space
    var extraScanPaths: [String] = []
    var launchAtLogin: Bool = false
    var language: String = "auto"      // auto | zh | en
    var showInMenuBar: Bool = true
    var invertSwipe: Bool = false
    var pinchToOpen: Bool = false

    // v2 新增
    var rememberLastPage: Bool = true   // 记住上次关闭时所在的页
    var returnHomeMinutes: Int = 0      // 关闭超过 N 分钟后回到首页；0 = 关闭
    var useF4: Bool = false             // F4 键打开/关闭
    var showInDock: Bool = false        // 在 Dock 显示图标
    var windowMode: Bool = false         // 轻量窗口模式（非全屏）
    var glassBackground: Bool = false    // 玻璃背景（不使用壁纸）

    init() {}

    /// 容错解码：任何字段缺失都用默认值，保证新增字段不会让旧 settings.json 解码失败。
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback
        }
        rows = v(.rows, 5)
        cols = v(.cols, 8)
        iconSize = v(.iconSize, 84)
        compactPages = v(.compactPages, true)
        backgroundPath = try? c.decodeIfPresent(String.self, forKey: .backgroundPath)
        blurRadius = v(.blurRadius, 45)
        textColorMode = v(.textColorMode, .auto)
        hideDock = v(.hideDock, true)
        hideSettingsButton = v(.hideSettingsButton, false)
        displayMode = v(.displayMode, .main)
        hotCorner = v(.hotCorner, .none)
        hotKey = try? c.decodeIfPresent(KeyCombo.self, forKey: .hotKey)
        extraScanPaths = v(.extraScanPaths, [])
        launchAtLogin = v(.launchAtLogin, false)
        language = v(.language, "auto")
        showInMenuBar = v(.showInMenuBar, true)
        invertSwipe = v(.invertSwipe, false)
        pinchToOpen = v(.pinchToOpen, false)
        rememberLastPage = v(.rememberLastPage, true)
        returnHomeMinutes = v(.returnHomeMinutes, 0)
        useF4 = v(.useF4, false)
        showInDock = v(.showInDock, false)
        windowMode = v(.windowMode, false)
        glassBackground = v(.glassBackground, false)
    }
}

// MARK: - Helpers

extension String {
    /// First letters of each word, with Chinese converted to pinyin initials.
    var lgInitials: String {
        let latin = (self as NSString).applyingTransform(.toLatin, reverse: false) ?? self
        let stripped = latin.applyingTransform(.stripDiacritics, reverse: false) ?? latin
        let words = stripped.split(whereSeparator: { !$0.isLetter && !$0.isNumber })
        return words.compactMap { $0.first.map { String($0).lowercased() } }.joined()
    }

    var lgNormalized: String {
        let latin = (self as NSString).applyingTransform(.toLatin, reverse: false) ?? self
        let stripped = latin.applyingTransform(.stripDiacritics, reverse: false) ?? latin
        return stripped.lowercased().replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "-", with: "")
            .replacingOccurrences(of: "_", with: "")
            .replacingOccurrences(of: ".", with: "")
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }
}
