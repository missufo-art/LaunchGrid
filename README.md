# LaunchGrid

给 macOS 补回"启动台"的原生应用 —— 全屏 App 网格、翻页、搜索、文件夹、拖拽排序、自动分类。

<p align="center">
  <img src="Assets/icon.png" width="180" alt="LaunchGrid 图标">
</p>

<p align="center">
  <a href="https://github.com/missufo-art/LaunchGrid/releases/latest"><img src="https://img.shields.io/github/v/release/missufo-art/LaunchGrid?label=release" alt="最新版本"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-000000?logo=apple" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift" alt="Swift">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/missufo-art/LaunchGrid" alt="MIT"></a>
</p>

原生 SwiftUI 实现（不是 Electron 套壳），打包后约 1.6 MB，菜单栏常驻、默认无 Dock 图标。

## 下载安装

直接下载打包好的应用：

**[⬇ LaunchGrid 1.0.0（macOS 14+）](https://github.com/missufo-art/LaunchGrid/releases/latest)**

1. 解压 zip，把 `LaunchGrid.app` 拖进「应用程序」
2. **首次打开需要绕过 Gatekeeper**（本应用是 ad-hoc 签名，未做公证）：
   ```bash
   xattr -cr /Applications/LaunchGrid.app
   open /Applications/LaunchGrid.app
   ```
   或者在访达里**右键 → 打开**，之后双击就能正常启动。
3. 按 `⌥Space` 唤出启动台；菜单栏右上角会出现九宫格图标

> 想自己编译？见下方[从源码构建](#从源码构建)。

## 功能

| 分类 | 能力 |
|---|---|
| 网格 | 自定义 3–9 行 / 4–12 列 / 图标 44–150，实时生效；自动紧凑排列 |
| 翻页 | 两指滑动、滚轮、页码点、方向键；一次滑动只翻一页（忽略惯性段） |
| 搜索 | 全名、任意片段、首字母（含中文拼音首字母，如 `wx` 找微信）；中英文名同时可搜 |
| 拖拽 | 拖到空位移动、拖到其他图标上悬停 0.5 秒合成文件夹、拖到右上角隐藏 |
| 文件夹 | 点开查看（可滚动）、点标题重命名、拖出移出、右键解散 |
| 自动分类 | 12 个类别，按「全名 → 关键词 → bundle id」三级匹配，分类文件夹前置；可一键撤销 |
| 排序 | 按名称 / 添加时间 / 最近打开；只重排顶层 App，文件夹原位 |
| 中文名 | 优先显示 App 自带的简体中文名（支持 macOS 26/27 的 `InfoPlist.loctable`） |
| 外观 | 模糊桌面壁纸 / 自选图片 / 玻璃背景；模糊度可调；文字按背景明暗自动变色 |
| 触发 | 全局快捷键（默认 `⌥Space`，可录制）、F4、屏幕触发角、双指捏合、菜单栏图标 |
| 行为 | 记住上次所在的页（可设超时回首页）、单击空白处关闭、轻量窗口模式 |
| 多屏 | 主屏幕 / Dock 所在屏 / 鼠标所在屏 / 当前激活屏 |
| 管理 | 隐藏 App、应用重命名、彻底卸载（移到废纸篓）、额外扫描路径、布局备份 / 恢复 / 重置 |
| 其他 | 登录时启动、简中 / 英文 |

## 系统要求

- macOS 14 及以上（在 macOS 27.3 + Swift 6.4 上开发验证）
- 从源码构建需要 Xcode 命令行工具

## 从源码构建

```bash
git clone https://github.com/missufo-art/LaunchGrid.git
cd LaunchGrid
./build.sh
cp -R build/LaunchGrid.app /Applications/
open /Applications/LaunchGrid.app
```

`build.sh` 会依次：编译 release → 生成图标（`Tools/makeicon.swift`）→ 组装 `build/LaunchGrid.app` → ad-hoc 签名。

> 脚本里的 `swift build` 带 `--disable-sandbox`。这是因为在受限 shell 里 SwiftPM 清单编译会被沙箱拦住；如果你在普通终端里构建，可以去掉这个参数。

## 使用

- **打开**：`⌥Space`（默认）、`F4`、触发角，或点菜单栏的九宫格图标
- **关闭**：`Esc`、单击任意空白处，或再按一次热键
- **启动应用**：单击图标；键盘用方向键移动选择、`Enter` 启动
- **右键空白处**：设置、紧凑排列、自动分类、排序方式、备份、重置
- **右键应用**：隐藏、重命名、在访达中显示、彻底卸载…
- **数据位置**：`~/Library/Application Support/LaunchGrid/`（`layout.json`、`settings.json`、`meta.json`、`Backups/`）

## 目录结构

```
Sources/LaunchGrid/
  main.swift            入口 + 命令行调试模式
  AppDelegate.swift     菜单栏图标、Dock 图标、捏合监视
  OverlayController.swift  全屏窗口、键盘/滚轮事件、热键与触发角
  LaunchpadView.swift   网格、拖拽、搜索栏、页码点
  FolderOverlay.swift   文件夹浮层
  Store.swift           布局持久化、备份、排序、自动分类
  LaunchVM.swift        界面状态与网格度量
  AppScanner.swift      扫描 App、解析中文本地化名
  AppClassifier.swift   分类规则
  AppUninstaller.swift  卸载（收集关联数据 → 废纸篓）
  MetaStore.swift       自定义名称、最近打开时间
  BackgroundRenderer.swift  壁纸模糊与明暗判定
  HotKeyManager.swift   Carbon 全局热键 / F4
  SettingsView.swift    设置界面
  L10n.swift            简中 / 英文文案
  DebugSnapshot.swift   离屏渲染快照（开发用）
Tools/makeicon.swift    图标生成器（CoreGraphics）
```

## 调试参数

```bash
./.build/release/LaunchGrid --classify          # 打印分类结果，检查规则质量
./.build/release/LaunchGrid --apply-classify    # 直接执行自动分类（先自动备份）
./.build/release/LaunchGrid --dump-settings     # 打印当前设置
./.build/release/LaunchGrid --snapshot out.png [--search 关键词] [--page n] [--glass]
```

`--snapshot` 会离屏渲染一帧界面并导出 PNG，用于在无法截屏的环境里验证排版。

## 已知限制

- **双指捏合打开**需要授予辅助功能权限，默认关闭；实际使用更推荐热键或触发角
- 没有竖向滚动模式、多选批量操作
- 无法导入 macOS 原生启动台的布局（需读取系统私有数据库）
- 界面语言只有简中和英文
- 发布包为 **ad-hoc 签名**（未做 Apple 公证与开发者签名），首次运行需按上文方式移除隔离属性或右键打开

## 许可

[MIT](LICENSE) © 2026 missufo-art
