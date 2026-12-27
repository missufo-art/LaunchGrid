import Foundation
import AppKit
import SwiftUI

/// 开发用：把启动台界面离屏渲染成 PNG，用于无屏幕录制权限时验证排版。
enum DebugSnapshot {
    static func run(path: String, search: String?, page: Int) {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let size = NSSize(width: 1600, height: 1000)
        let win = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                           styleMask: .borderless, backing: .buffered, defer: false)
        win.level = .screenSaver
        let probe = CommandLine.arguments.contains("--probe")
        let probeFolder = CommandLine.arguments.contains("--probe-folder")
        let root: AnyView = probe
            ? AnyView(ProbeView())
            : (probeFolder
               ? AnyView(ProbeFolderView())
               : AnyView(LaunchpadView()))
        let host = NSHostingView(rootView: root)
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]

        let container = NSView(frame: NSRect(origin: .zero, size: size))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.black.cgColor
        if CommandLine.arguments.contains("--glass") {
            container.layer?.backgroundColor = NSColor.clear.cgColor
            let glass = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
            glass.material = .hudWindow
            glass.blendingMode = .behindWindow
            glass.state = .active
            glass.autoresizingMask = [.width, .height]
            container.addSubview(glass)
        }
        let imageView = NSImageView(frame: NSRect(origin: .zero, size: size))
        imageView.imageScaling = .scaleAxesIndependently
        imageView.autoresizingMask = [.width, .height]
        container.addSubview(imageView)
        let dim = NSView(frame: NSRect(origin: .zero, size: size))
        dim.wantsLayer = true
        dim.autoresizingMask = [.width, .height]
        container.addSubview(dim)
        container.addSubview(host)
        win.contentView = container
        BackgroundRenderer.shared.onUpdate = { image, isDark in
            imageView.image = image
            dim.layer?.backgroundColor = NSColor.black.withAlphaComponent(isDark ? 0.28 : 0.12).cgColor
        }
        BackgroundRenderer.shared.update(settings: Store.shared.settings, screen: NSScreen.main)
        win.orderFront(nil)
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if let idx = CommandLine.arguments.firstIndex(of: "--cols"), idx + 1 < CommandLine.arguments.count,
           let n = Int(CommandLine.arguments[idx + 1]) {
            Store.shared.settings.cols = n
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            LaunchVM.shared.setPage(page)
            if let search = search {
                LaunchVM.shared.searchText = search
                LaunchVM.shared.searchResults = Store.shared.search(search)
                LaunchVM.shared.selectedSearch = 0
            }
            if CommandLine.arguments.contains("--folder") {
                let store = Store.shared
                store.drop(.grid(0), onFlat: 1, combine: true)
                LaunchVM.shared.openFolderId = store.layout.folders.keys.first
            }
            if CommandLine.arguments.contains("--autoclassify") {
                Store.shared.autoCategorize()
            }
            if CommandLine.arguments.contains("--open-largest-folder") {
                let store = Store.shared
                let largest = store.layout.folders.values.max { $0.items.count < $1.items.count }
                LaunchVM.shared.openFolderId = largest?.id
            }
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
            let store = Store.shared
            print("apps=\(store.apps.count) pages=\(store.pageCount) folders=\(store.layout.folders.count) openFolderId=\(LaunchVM.shared.openFolderId ?? "nil")")
            var desc: [String] = []
            for i in 0..<min(10, store.capacity) {
                switch store.slot(atFlat: i) {
                case .app(let id): desc.append("app:\(store.app(id)?.name ?? id)")
                case .folder(let fid): desc.append("FOLDER:\(store.layout.folders[fid]?.name ?? "?")")
                case .none: desc.append("nil")
                }
            }
            print("page0: \(desc.joined(separator: " | "))")
            let m = GridMetrics(size: CGSize(width: 1600, height: 1000), settings: store.settings)
            print("metrics cols=\(m.cols) rows=\(m.rows) cellW=\(Int(m.cellW)) cellH=\(Int(m.cellH)) hPad=\(Int(m.hPad)) cap=\(store.capacity) vmPage=\(LaunchVM.shared.page) pageCount=\(store.pageCount)")
            print("host=\(host.frame)")
            dump(host.frame)

            if CommandLine.arguments.contains("--tapcheck") {
                let v = LaunchpadView()
                let mm = GridMetrics(size: CGSize(width: 1600, height: 1000), settings: store.settings)
                var pts: [(String, CGPoint)] = [
                    ("图标格中心", mm.center(row: 0, col: 0)),
                    ("搜索栏", CGPoint(x: 800, y: 40)),
                    ("页码点", CGPoint(x: 800, y: 970)),
                    ("左边缘空白", CGPoint(x: 20, y: 500)),
                    ("网格上方空白", CGPoint(x: 800, y: 88))
                ]
                for i in 0..<store.capacity where store.slot(atFlat: i) == nil {
                    pts.append(("空格子#\(i)", mm.center(row: i / mm.cols, col: i % mm.cols)))
                    break
                }
                for (name, p) in pts {
                    print("tapcheck \(name) (\(Int(p.x)),\(Int(p.y))) blank=\(v.isBlank(p, metrics: mm))")
                }
            }

            var wrote = false
            // 1) 优先用窗口服务器合成结果（包含材质、阴影等真实效果）
            if let cg = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(win.windowNumber),
                                                [.boundsIgnoreFraming, .nominalResolution]) {
                let rep = NSBitmapImageRep(cgImage: cg)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: path))
                    print("snapshot (windowserver) written: \(path) \(cg.width)x\(cg.height)")
                    wrote = true
                }
            }
            // 2) 回退：直接缓存绘制
            if !wrote, let view = win.contentView,
               let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: URL(fileURLWithPath: path))
                    print("snapshot (cachedisplay) written: \(path)")
                    wrote = true
                }
            }
            if !wrote { print("snapshot FAILED") }
            exit(0)
        }
        app.run()
    }
}

struct ProbeFolderView: View {
    var body: some View {
        let f = Store.shared.layout.folders.values.first
        VStack(spacing: 20) {
            Text("folder name=\(f?.name ?? "nil") items=\(f?.items.count ?? 0)")
                .font(.system(size: 30, weight: .bold))
                .foregroundColor(.white)
            Text("apps=\(Store.shared.apps.count)")
                .font(.system(size: 24))
                .foregroundColor(.yellow)
            FolderIcon(folder: f)
                .frame(width: 220, height: 220)
            Text("below is raw image")
                .foregroundColor(.white)
            if let id = f?.items.first, let info = Store.shared.app(id) {
                Image(nsImage: IconCache.shared.icon(for: info.path))
                    .resizable()
                    .frame(width: 120, height: 120)
            } else {
                Text("no app resolved").foregroundColor(.red)
            }
        }
        .frame(width: 1600, height: 1000)
    }
}

struct ProbeView: View {
    var body: some View {
        HStack(spacing: 0) {
            // A: GeometryReader + ignoresSafeArea
            GeometryReader { geo in
                ZStack {
                    Color.black
                    Text("A \(Int(geo.size.width))x\(Int(geo.size.height))")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundColor(.white)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .ignoresSafeArea()

            // B: GeometryReader, no ignoresSafeArea
            GeometryReader { geo in
                ZStack {
                    Color.black
                    Text("B \(Int(geo.size.width))x\(Int(geo.size.height))")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundColor(.green)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .frame(width: 1600, height: 1000)
    }
}
