import Foundation

enum Lang {
    case zh, en
}

enum L10n {
    static var current: Lang {
        let setting = Store.shared.settings.language
        if setting == "zh" { return .zh }
        if setting == "en" { return .en }
        let lang = Locale.preferredLanguages.first ?? "en"
        return lang.hasPrefix("zh") ? .zh : .en
    }

    static func t(_ key: String) -> String {
        let entry = table[key]
        switch current {
        case .zh: return entry?.zh ?? key
        case .en: return entry?.en ?? key
        }
    }

    private struct Entry { let zh: String; let en: String }

    private static let table: [String: Entry] = [
        "search.placeholder": Entry(zh: "搜索", en: "Search"),
        "drag.hide": Entry(zh: "拖到这里隐藏", en: "Drop here to hide"),
        "settings": Entry(zh: "设置…", en: "Settings…"),
        "menu.open": Entry(zh: "打开启动台", en: "Open Launchpad"),
        "menu.settings": Entry(zh: "设置…", en: "Settings…"),
        "menu.quit": Entry(zh: "退出", en: "Quit"),
        "ctx.hide": Entry(zh: "隐藏", en: "Hide"),
        "ctx.showInFinder": Entry(zh: "在访达中显示", en: "Show in Finder"),
        "ctx.rename": Entry(zh: "重命名", en: "Rename"),
        "ctx.dissolve": Entry(zh: "解散文件夹", en: "Dissolve Folder"),
        "ctx.refresh": Entry(zh: "重新扫描 App", en: "Rescan Apps"),
        "ctx.compact": Entry(zh: "紧凑排列（消除空隙）", en: "Compact Pages"),
        "ctx.backup": Entry(zh: "备份当前布局", en: "Back Up Layout"),
        "ctx.reset": Entry(zh: "重置布局", en: "Reset Layout"),
        "folder.untitled": Entry(zh: "未命名", en: "Untitled"),
        "folder.name": Entry(zh: "文件夹名称", en: "Folder name"),

        "set.title": Entry(zh: "启动台设置", en: "LaunchGrid Settings"),
        "set.grid": Entry(zh: "网格", en: "Grid"),
        "set.rows": Entry(zh: "行数", en: "Rows"),
        "set.cols": Entry(zh: "列数", en: "Columns"),
        "set.iconSize": Entry(zh: "图标大小", en: "Icon size"),
        "set.compact": Entry(zh: "自动紧凑（消除空隙）", en: "Compact pages automatically"),
        "set.appearance": Entry(zh: "外观", en: "Appearance"),
        "set.background": Entry(zh: "背景图片", en: "Background image"),
        "set.choose": Entry(zh: "选择图片…", en: "Choose Image…"),
        "set.useWallpaper": Entry(zh: "使用桌面壁纸", en: "Use Desktop Wallpaper"),
        "set.blur": Entry(zh: "模糊程度", en: "Blur"),
        "set.textColor": Entry(zh: "图标文字颜色", en: "Label color"),
        "set.auto": Entry(zh: "自动", en: "Auto"),
        "set.light": Entry(zh: "浅色", en: "Light"),
        "set.dark": Entry(zh: "深色", en: "Dark"),
        "set.hideDock": Entry(zh: "打开时隐藏 Dock", en: "Hide Dock when open"),
        "set.hideSettingsBtn": Entry(zh: "隐藏搜索栏的设置按钮", en: "Hide settings button in search bar"),
        "set.trigger": Entry(zh: "触发方式", en: "Triggers"),
        "set.hotkey": Entry(zh: "全局快捷键", en: "Global hot key"),
        "set.record": Entry(zh: "点击后按下新快捷键", en: "Click, then press a new shortcut"),
        "set.clear": Entry(zh: "清除", en: "Clear"),
        "set.hotCorner": Entry(zh: "触发角", en: "Hot corner"),
        "set.corner.none": Entry(zh: "关闭", en: "Off"),
        "set.corner.topLeft": Entry(zh: "左上", en: "Top Left"),
        "set.corner.topRight": Entry(zh: "右上", en: "Top Right"),
        "set.corner.bottomLeft": Entry(zh: "左下", en: "Bottom Left"),
        "set.corner.bottomRight": Entry(zh: "右下", en: "Bottom Right"),
        "set.pinch": Entry(zh: "双指捏合打开（需辅助功能权限）", en: "Pinch to open (needs Accessibility)"),
        "set.invertSwipe": Entry(zh: "反转翻页滑动方向", en: "Invert swipe direction"),
        "set.blankClose": Entry(zh: "单击空白处关闭", en: "Click blank area to close"),
        "set.display": Entry(zh: "显示屏幕", en: "Display"),
        "set.display.main": Entry(zh: "主屏幕", en: "Main display"),
        "set.display.dock": Entry(zh: "Dock 所在屏幕", en: "Display with Dock"),
        "set.display.cursor": Entry(zh: "鼠标所在屏幕", en: "Display with cursor"),
        "set.system": Entry(zh: "系统", en: "System"),
        "set.launchAtLogin": Entry(zh: "登录时启动", en: "Launch at login"),
        "set.menuBar": Entry(zh: "显示菜单栏图标", en: "Show menu bar icon"),
        "set.language": Entry(zh: "语言", en: "Language"),
        "set.lang.auto": Entry(zh: "跟随系统", en: "System"),
        "set.apps": Entry(zh: "App 来源", en: "App Sources"),
        "set.extraPaths": Entry(zh: "额外扫描路径（外接硬盘 / Homebrew 等）", en: "Extra scan paths (external drives / Homebrew)"),
        "set.addPath": Entry(zh: "添加路径…", en: "Add Path…"),
        "set.rescan": Entry(zh: "立即重新扫描", en: "Rescan Now"),
        "set.hiddenApps": Entry(zh: "隐藏的 App", en: "Hidden Apps"),
        "set.noHidden": Entry(zh: "没有被隐藏的 App", en: "No hidden apps"),
        "set.restore": Entry(zh: "恢复", en: "Restore"),
        "set.backup": Entry(zh: "布局备份", en: "Layout Backup"),
        "set.backupNow": Entry(zh: "立即备份", en: "Back Up Now"),
        "set.resetLayout": Entry(zh: "重置布局", en: "Reset Layout"),
        "set.noBackup": Entry(zh: "还没有备份", en: "No backups yet"),
        "set.about": Entry(zh: "关于", en: "About"),
        "set.appsCount": Entry(zh: "已识别 App", en: "Apps detected"),
        "set.ok": Entry(zh: "好", en: "OK"),
        "set.backupDone": Entry(zh: "已备份", en: "Backup saved"),
        "set.restored": Entry(zh: "已恢复", en: "Restored"),
        "set.resetDone": Entry(zh: "布局已重置", en: "Layout reset"),
        "set.rescanDone": Entry(zh: "扫描完成", en: "Scan complete"),
        "set.loginFailed": Entry(zh: "设置登录项失败", en: "Could not update login item"),
        "set.undo": Entry(zh: "撤销", en: "Undo"),

        "cat.development": Entry(zh: "开发", en: "Developer"),
        "cat.design": Entry(zh: "设计图像", en: "Design"),
        "cat.media": Entry(zh: "影音娱乐", en: "Media"),
        "cat.social": Entry(zh: "通讯社交", en: "Social"),
        "cat.browser": Entry(zh: "浏览器", en: "Browsers"),
        "cat.finance": Entry(zh: "金融购物", en: "Finance"),
        "cat.education": Entry(zh: "学习阅读", en: "Learning"),
        "cat.game": Entry(zh: "游戏", en: "Games"),
        "cat.productivity": Entry(zh: "效率办公", en: "Productivity"),
        "cat.utility": Entry(zh: "实用工具", en: "Utilities"),
        "cat.system": Entry(zh: "系统", en: "System"),
        "cat.other": Entry(zh: "其他", en: "Other"),

        "set.autoClassify": Entry(zh: "自动分类（文件夹前置）", en: "Auto Classify (folders first)"),
        "set.autoClassifyDone": Entry(zh: "已自动分类，原布局已备份", en: "Classified. Previous layout backed up"),
        "set.undoAutoClassify": Entry(zh: "撤销自动分类", en: "Undo Auto Classify"),
        "ctx.autoClassify": Entry(zh: "自动分类（文件夹前置）", en: "Auto Classify (folders first)"),

        // v2
        "ctx.sort": Entry(zh: "排序方式", en: "Sort By"),
        "sort.name": Entry(zh: "按名称", en: "Name"),
        "sort.added": Entry(zh: "按添加时间", en: "Date Added"),
        "sort.recent": Entry(zh: "按最近打开", en: "Recently Opened"),
        "sort.done": Entry(zh: "已重新排序，原布局已备份", en: "Sorted. Previous layout backed up"),
        "ctx.uninstall": Entry(zh: "彻底卸载…", en: "Uninstall Completely…"),
        "uninstall.title": Entry(zh: "彻底卸载这个 App？", en: "Uninstall this app completely?"),
        "uninstall.desc": Entry(zh: "以下文件会一起移到废纸篓（可在废纸篓中恢复）：", en: "The following items will be moved to Trash (you can restore them later):"),
        "uninstall.confirm": Entry(zh: "移到废纸篓", en: "Move to Trash"),
        "uninstall.cancel": Entry(zh: "取消", en: "Cancel"),
        "uninstall.done": Entry(zh: "已卸载", en: "Uninstalled"),
        "rename.title": Entry(zh: "重命名（仅影响启动台里的显示）", en: "Rename (display name in LaunchGrid only)"),

        "set.behavior": Entry(zh: "行为", en: "Behavior"),
        "set.rememberPage": Entry(zh: "记住上次所在的页", en: "Remember last page"),
        "set.returnHome": Entry(zh: "关闭超过多久后回到首页", en: "Return to first page after"),
        "set.returnHome.off": Entry(zh: "不自动回首页", en: "Never"),
        "set.f4": Entry(zh: "F4 键打开 / 关闭", en: "F4 key to open / close"),
        "set.f4.failed": Entry(zh: "F4 已被系统占用，请在系统设置 › 键盘里释放", en: "F4 is taken by the system. Free it in System Settings › Keyboard"),
        "set.dockIcon": Entry(zh: "在 Dock 中显示图标", en: "Show icon in Dock"),
        "set.windowMode": Entry(zh: "轻量窗口模式（非全屏）", en: "Lightweight window mode"),
        "set.glass": Entry(zh: "玻璃背景（不使用壁纸）", en: "Glass background (no wallpaper)"),
        "set.display.active": Entry(zh: "当前激活屏幕", en: "Active display")
    ]
}
