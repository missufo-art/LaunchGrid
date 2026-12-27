import Foundation

enum AppCategory: String, CaseIterable {
    case development
    case design
    case media
    case social
    case browser
    case finance
    case education
    case game
    case productivity
    case utility
    case system
    case other

    var displayName: String {
        switch self {
        case .development: return L10n.t("cat.development")
        case .design: return L10n.t("cat.design")
        case .media: return L10n.t("cat.media")
        case .social: return L10n.t("cat.social")
        case .browser: return L10n.t("cat.browser")
        case .finance: return L10n.t("cat.finance")
        case .education: return L10n.t("cat.education")
        case .game: return L10n.t("cat.game")
        case .productivity: return L10n.t("cat.productivity")
        case .utility: return L10n.t("cat.utility")
        case .system: return L10n.t("cat.system")
        case .other: return L10n.t("cat.other")
        }
    }
}

enum AppClassifier {

    struct Rule {
        let category: AppCategory
        var exact: [String] = []     // 全名精确匹配（避免 "arc" 命中 ArcZip 这类误判）
        var name: [String] = []      // 名称子串匹配（≤4 字符时自动降级为词边界匹配）
        var bundle: [String] = []    // bundle id 前缀/包含匹配
    }

    /// 按顺序匹配，先命中者胜出（越具体的类别越靠前）。
    static let rules: [Rule] = [
        Rule(category: .development,
             exact: ["codex", "cursor", "windsurf", "claude", "warp", "ghostty", "iterm2", "iterm",
                     "terminal", "xcode", "docker", "postman", "insomnia", "simulator", "instruments"],
             name: ["visual studio", "vscode", "jetbrains", "intellij", "pycharm", "webstorm", "goland",
                    "rider", "datagrip", "eclipse", "netbeans", "android studio", "sublime text",
                    "textmate", "bbedit", "nova", "sourcetree", "github desktop", "tower", "forklift",
                    "charles", "proxyman", "wireshark", "coderunner", "anaconda", "jupyter",
                    "nodejs", "pyenv", "终端", "开发者", "代码", "编程", "数据库", "接口调试", "ssh客户端"],
             bundle: ["com.apple.dt.", "com.microsoft.vscode", "com.jetbrains.", "com.docker.",
                      "com.google.android.studio", "com.github.", "com.postmanlabs",
                      "dev.warp.", "com.mitchellh.ghostty", "com.googlecode.iterm2",
                      "net.kovidgoyal.kitty", "io.alacritty", "com.todesktop", "com.openai.codex"]),

        Rule(category: .design,
             exact: ["photopea", "image playground"],
             name: ["photoshop", "illustrator", "indesign", "lightroom", "after effects", "premiere",
                    "acrobat", "figma", "sketch", "affinity", "canva", "gimp", "inkscape",
                    "blender", "cinema 4d", "maya", "3ds max", "autocad", "rhino", "sketchup",
                    "procreate", "pixelmator", "acorn", "capture one", "darktable", "rawtherapee",
                    "krita", "scribus", "principle", "framer", "webflow", "sketchbook", "zbrush",
                    "houdini", "substance", "lunacy", "cad", "设计", "美图", "修图", "绘图", "画图",
                    "抠图", "建模", "渲染", "图像生成"],
             bundle: ["com.adobe.", "com.figma.", "com.bohemiancoding.sketch", "com.affinity.",
                      "com.pixelmator.", "org.gimp.", "org.inkscape.", "org.blender.",
                      "com.autodesk.", "com.maxon.", "com.canva.", "com.seriflabs.affinity"]),

        Rule(category: .media,
             exact: ["tv", "music", "photos", "podcasts", "quicktime player", "imovie", "garageband",
                     "iina", "vlc", "mpv", "dvd player", "photo booth", "voice memos", "aptv"],
             name: ["music", "final cut", "logic pro", "spotify", "netflix", "youtube", "capcut", "剪映",
                    "audition", "audacity", "appletv", "apple tv", "plex", "kodi", "infuse", "movist",
                    "播放器", "网易云音乐", "qq音乐", "酷狗", "酷我", "虾米", "kugou", "kuwo", "tidal",
                    "soundcloud", "audible", "有声", "录音", "screenflow", "camtasia", "obs",
                    "handbrake", "permute", "downie", "视频", "音频", "音乐", "剪辑", "影视",
                    "iptv", "直播", "电视", "播客", "照片"],
             bundle: ["com.apple.Music", "com.apple.Photos", "com.apple.QuickTimePlayerX",
                      "com.apple.TV", "com.apple.podcasts", "com.apple.garageband",
                      "com.apple.iMovie", "com.apple.FinalCut", "com.apple.Logic",
                      "com.apple.DVDPlayer", "com.apple.PhotoBooth", "com.apple.VoiceMemos",
                      "org.videolan.vlc", "com.colliderli.iina", "io.mpv", "com.spotify.client",
                      "com.netflix.", "com.google.youtube", "com.obsproject."]),

        Rule(category: .social,
             exact: ["tim", "qq", "wechat", "微信", "line", "arc", "slack", "discord", "skype",
                     "zoom", "telegram", "whatsapp", "signal", "messages", "信息", "facetime",
                     "ayugram", "doubao", "豆包", "元宝", "抖音", "douyin", "tiktok"],
             name: ["dingtalk", "钉钉", "feishu", "飞书", "lark", "腾讯会议", "wecom", "企业微信",
                    "微博", "weibo", "twitter", "facebook", "instagram", "reddit", "threads",
                    "mastodon", "bluesky", "microsoft teams", "tencent meeting", "社交", "聊天",
                    "通讯", "视频会议", "小红书"],
             bundle: ["com.tencent.xinWeChat", "com.tencent.qq", "com.tencent.meeting",
                      "com.tencent.weworkmac", "com.electron.lark", "com.alibaba.DingTalkMac",
                      "org.telegram.desktop", "com.tinyspeck.slackmacapp", "com.hnc.Discord",
                      "com.skype.skype", "us.zoom.xos", "com.apple.MobileSMS", "com.apple.FaceTime",
                      "net.whatsapp.WhatsApp", "jp.naver.line.mac", "org.signal.Signal",
                      "com.microsoft.teams", "com.bytedance", "com.tencent.yuanbao"]),

        Rule(category: .browser,
             exact: ["safari", "google chrome", "firefox", "microsoft edge", "edge", "brave",
                     "opera", "vivaldi", "chromium", "orion", "sidekick", "zen browser", "arc"],
             name: ["duckduckgo", "tor browser", "浏览器", "browser"],
             bundle: ["com.apple.Safari", "com.google.Chrome", "org.mozilla.firefox",
                      "com.microsoft.edgemac", "company.thebrowser.Browser", "com.brave.Browser",
                      "com.operasoftware.Opera", "org.vivaldi.Vivaldi", "com.duckduckgo.macos.browser"]),

        Rule(category: .finance,
             exact: ["stocks", "wallet", "tradingview"],
             name: ["alipay", "支付宝", "taobao", "淘宝", "京东", "pinduoduo", "拼多多", "meituan",
                    "美团", "eleme", "饿了么", "银行", "bank", "招行", "工商银行", "建设银行",
                    "农业银行", "中国银行", "交通银行", "moneywiz", "gnucash", "同花顺", "东方财富",
                    "雪球", "xueqiu", "富途", "futubull", "股票", "基金", "记账", "理财", "支付",
                    "钱包", "crypto", "binance", "coinbase", "闲鱼", "xianyu", "amazon", "ebay",
                    "购物", "海淘"],
             bundle: ["com.alipay", "com.taobao", "com.jd", "com.eg.android.AlipayGphone",
                      "cn.com.icbc", "com.cmbchina", "com.abc.", "com.boc.", "com.xueqiu",
                      "com.eastmoney", "com.tonghuashun", "com.tradingview", "com.apple.Stocks"]),

        Rule(category: .education,
             exact: ["books", "book", "dictionary", "kindle", "anki", "news", "知乎", "zhihu"],
             name: ["weread", "微信读书", "duokan", "多看", "扇贝", "百词斩", "墨墨", "欧路词典",
                    "eudic", "词典", "translate", "翻译", "有道", "coursera", "udemy", "duolingo",
                    "得到", "樊登", "reader", "阅读", "读书", "图书", "marginnote", "notability",
                    "goodnotes", "evernote", "印象笔记", "学习", "课程", "课堂", "背单词", "单词",
                    "新闻"],
             bundle: ["com.amazon.kindle", "com.tencent.weread", "com.qq.reader", "net.eudic",
                      "com.youdao", "com.ankiapp", "com.marginnote", "com.goodnotesapp",
                      "com.notability", "com.duolingo", "com.apple.Books", "com.apple.Dictionary",
                      "com.apple.news"]),

        Rule(category: .game,
             exact: ["chess", "games", "steam", "国际象棋"],
             name: ["epic games", "游戏", "genshin", "原神", "minecraft", "我的世界", "battle.net",
                    "暴雪", "blizzard", "gog galaxy", "origin", "uplay", "ubisoft", "nintendo",
                    "playstation", "xbox", "emulator", "模拟器", "openemu", "retroarch",
                    "英雄联盟", "王者荣耀", "overwatch", "守望先锋", "hearthstone", "炉石",
                    "starcraft", "星际争霸", "diablo", "暗黑", "stardew", "星露谷", "factorio",
                    "civilization", "文明", "total war", "全面战争", "samsara"],
             bundle: ["com.valvesoftware.steam", "com.epicgames.", "com.blizzard.",
                      "com.mojang.minecraft", "com.nintendo.", "com.sony.playstation",
                      "org.openemu.OpenEmu", "org.libretro.retroarch", "com.tencent.tmgp",
                      "com.apple.Chess", "com.apple.Games"]),

        Rule(category: .productivity,
             exact: ["notes", "备忘录", "calendar", "日历", "reminders", "提醒事项", "contacts",
                     "通讯录", "mail", "邮件", "calculator", "计算器", "passwords", "keychain access",
                     "钥匙串访问", "freeform", "无边记", "textedit", "stickies", "journal", "天气",
                     "weather", "shortcuts", "腾讯文档", "tencentdocs"],
             name: ["microsoft word", "microsoft excel", "microsoft powerpoint", "keynote", "numbers",
                    "pages", "wps", "office", "notion", "obsidian", "bear", "ulysses", "typora",
                    "marktext", "outlook", "ticktick", "滴答", "todoist", "things", "omnifocus",
                    "fantastical", "1password", "bitwarden", "alfred", "raycast", "clipboard",
                    "剪贴板", "剪切板", "石墨", "shimo", "思维导图", "xmind", "mindnode", "todo",
                    "任务", "日程", "笔记", "文档", "表格", "演示", "密码", "效率", "待办"],
             bundle: ["com.microsoft.Word", "com.microsoft.Excel", "com.microsoft.Powerpoint",
                      "com.microsoft.Outlook", "com.apple.iWork.", "com.apple.Notes",
                      "com.apple.iCal", "com.apple.reminders", "com.apple.AddressBook",
                      "com.apple.mail", "com.apple.calculator", "com.apple.Passwords",
                      "com.apple.KeychainAccess", "com.apple.Freeform", "com.apple.Stocks",
                      "com.apple.weather", "notion.id", "md.obsidian", "com.ticktick.task",
                      "com.todoist", "com.culturedcode.ThingsMac", "com.raycast.macos",
                      "com.runningwithcrayons.Alfred", "cn.wps.wpsmac", "com.xmind",
                      "com.apple.TextEdit", "com.apple.Stickies", "com.apple.journal",
                      "com.apple.shortcuts", "com.tencent.tdocs"]),

        Rule(category: .utility,
             exact: ["preview", "clock", "home", "maps", "image capture", "screenshot", "活动监视器",
                     "activity monitor", "console", "控制台", "system settings", "系统设置",
                     "disk utility", "磁盘工具", "font book", "字体册", "time machine",
                     "时间机器", "screen sharing", "屏幕共享", "airport utility", "screenshot",
                     "bluetooth file exchange", "print center", "utm", "rssh", "flipclock",
                     "logioptionsplus", "光速云"],
             name: ["cleaner", "清理", "uninstall", "卸载", "unarchiver", "archiver", "rar", "zip",
                    "7z", "keka", "betterzip", "截图", "snipaste", "录屏", "istat", "menubar",
                    "battery", "电池", "输入法", "sogou", "搜狗", "百度", "vmware", "parallels",
                    "virtualbox", "虚拟机", "transmit", "filezilla", "cyberduck", "传输", "ftp",
                    "ssh", "clipy", "maccy", "alt-tab", "rectangle", "magnet", "karabiner",
                    "bettertouchtool", "工具", "助手", "优化", "加速", "同步", "备份", "下载",
                    "aria2", "motrix", "thunder", "迅雷", "transmission", "qbittorrent",
                    "tailscale", "clash", "verge", "utm", "etcher", "balena", "windows app",
                    "向日葵", "awesun", "todesk", "远程", "snapzy", "displaybuddy", "runcat",
                    "mactracker", "localsend", "winbox", "logi", "options+", "driver", "驱动",
                    "路由器", "router", "镜像", "刻录", "flash", "vnc", "远程桌面", "网盘",
                    "netdisk", "speed test", "finalshell", "status", "状态栏", "菜单栏",
                    "monitorcontrol", "rssh", "zipmaster"],
             bundle: ["com.drbuho.", "com.nektony.", "com.macpaw.", "com.cleanmymac",
                      "com.tunabellysoftware", "com.keka", "com.aone.keka", "com.snipaste",
                      "com.istatmenus", "com.bjango.istatmenus", "com.vmware.", "com.parallels.",
                      "org.virtualbox", "com.panic.transmit", "org.filezilla-project",
                      "com.alt-tab", "com.knollsoft.Rectangle", "com.karabiner-elements",
                      "com.hegenberg.BetterTouchTool", "com.xunlei.thunder", "org.transmissionbt",
                      "com.qbittorrent", "com.apple.DiskUtility", "com.apple.FontBook",
                      "com.apple.TimeMachine", "com.apple.Screenshot", "com.apple.ScreenSharing",
                      "com.apple.Bluetooth", "com.apple.systempreferences", "com.apple.ActivityMonitor",
                      "com.apple.Console", "com.apple.Preview", "com.apple.Clock", "com.apple.Home",
                      "com.apple.Maps", "com.apple.ImageCapture", "com.apple.airport.airportutility",
                      "io.tailscale", "com.electron.motrix", "com.baidu.netdisk",
                      "com.logitech", "com.vmware.fusion", "com.blackmagicdesign"]),

        Rule(category: .system,
             exact: ["about this mac", "关于本机", "launchpad", "启动台", "聚焦", "spotlight"],
             name: ["系统设置", "系统偏好", "system preferences", "访达", "finder", "磁盘工具",
                    "钥匙串访问", "屏幕共享", "隔空投送", "调度中心", "自动操作", "脚本编辑器",
                    "无线诊断", "目录实用工具", "系统信息", "颜色同步", "数字测色计", "关于本机"],
             bundle: ["com.apple.systempreferences", "com.apple.ActivityMonitor",
                      "com.apple.Console", "com.apple.finder", "com.apple.DiskUtility",
                      "com.apple.FontBook", "com.apple.TimeMachine", "com.apple.ScreenSharing",
                      "com.apple.AboutThisMacLauncher", "com.apple.automator",
                      "com.apple.ScriptEditor2", "com.apple.Spotlight", "com.apple.siri.launcher",
                      "com.apple.exposelauncher", "com.apple.launchpad", "com.apple.dock",
                      "com.apple.controlcenter", "com.apple.notificationcenterui",
                      "com.apple.wifi", "com.apple.airport.airportutility"])
    ]

    // MARK: - Matching

    /// 把名称拆成词（同时处理驼峰与非字母数字分隔）。
    static func tokenize(_ text: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        for ch in text {
            if ch.isUppercase, !current.isEmpty {
                tokens.append(current.lowercased())
                current = String(ch)
            } else if ch.isLetter || ch.isNumber {
                current.append(ch)
            } else if !current.isEmpty {
                tokens.append(current.lowercased())
                current = ""
            }
        }
        if !current.isEmpty { tokens.append(current.lowercased()) }
        return tokens
    }

    static func classify(_ app: AppInfo) -> AppCategory {
        // 中文名与英文原名都要参与匹配，避免本地化后规则失效
        let names = app.alias.isEmpty ? [app.name] : [app.name, app.alias]
        let lowerNames = names.map { $0.lowercased().trimmingCharacters(in: .whitespaces) }
        let compacts = names.map { $0.lgNormalized }
        let tokenSets = names.map { tokenize($0) }
        let bundle = app.id.lowercased()

        for rule in rules {
            for exact in rule.exact {
                let e = exact.lowercased()
                if lowerNames.contains(e) { return rule.category }
            }
            for keyword in rule.name {
                let k = keyword.lowercased()
                if k.count <= 4 {
                    // 短关键词只做词边界匹配，避免 arc 命中 Archive、tim 命中 Time Machine
                    if tokenSets.contains(where: { $0.contains(k) }) { return rule.category }
                } else {
                    let kc = k.replacingOccurrences(of: " ", with: "")
                    if lowerNames.contains(where: { $0.contains(k) }) || compacts.contains(where: { $0.contains(kc) }) {
                        return rule.category
                    }
                }
            }
            for keyword in rule.bundle {
                let k = keyword.lowercased()
                if bundle.hasPrefix(k) || bundle.contains(k) { return rule.category }
            }
        }
        if bundle.hasPrefix("com.apple.") { return .system }
        return .other
    }
}
