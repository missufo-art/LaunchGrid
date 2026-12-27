import Foundation
import AppKit
import SwiftUI

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class OverlayController {
    static let shared = OverlayController()

    private var window: OverlayWindow?
    private var containerView: NSView?
    private var backgroundView: NSImageView?
    private var glassView: NSVisualEffectView?
    private var dimView: NSView?
    private var monitors: [Any] = []
    private let vm = LaunchVM.shared
    private let store = Store.shared
    private var scrollAccum: CGFloat = 0
    private var lastScrollTime = Date.distantPast
    private var lastTurnTime = Date.distantPast
    private var lastScrollSign: Int = 0
    private var magnifyAccum: CGFloat = 0
    private var lastPage = 0
    private var lastClosedAt = Date.distantPast

    // MARK: - Show / hide

    func toggle() {
        if vm.isVisible { hide() } else { show() }
    }

    func show() {
        guard !vm.isVisible else { return }
        let screen = targetScreen()
        let win = window ?? makeWindow()
        window = win

        let windowMode = store.settings.windowMode
        var frame = screen.frame
        if windowMode {
            let vf = screen.visibleFrame
            let w = vf.width * 0.82
            let h = vf.height * 0.8
            frame = NSRect(x: vf.midX - w / 2, y: vf.midY - h / 2, width: w, height: h)
        } else if !store.settings.hideDock {
            frame = screen.visibleFrame
        }
        win.setFrame(frame, display: true)
        win.level = windowMode ? .floating : .screenSaver
        win.hasShadow = windowMode
        containerView?.layer?.cornerRadius = windowMode ? 20 : 0
        containerView?.layer?.masksToBounds = windowMode
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        if windowMode {
            NSApp.presentationOptions = []
        } else if store.settings.hideDock {
            NSApp.presentationOptions = [.hideDock, .autoHideMenuBar]
        } else {
            NSApp.presentationOptions = [.autoHideMenuBar]
        }

        // 背景：玻璃 or 壁纸
        let glass = store.settings.glassBackground
        glassView?.isHidden = !glass
        containerView?.layer?.backgroundColor = glass ? NSColor.clear.cgColor : NSColor.black.cgColor
        if glass {
            backgroundView?.image = nil
            BackgroundRenderer.shared.isDark = true
            dimView?.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.18).cgColor
        }

        // 页码：记住上次位置 / 超时回首页
        var startPage = 0
        if store.settings.rememberLastPage {
            startPage = lastPage
            let minutes = store.settings.returnHomeMinutes
            if minutes > 0, Date().timeIntervalSince(lastClosedAt) > Double(minutes) * 60 {
                startPage = 0
            }
        }

        vm.page = startPage
        vm.searchText = ""
        vm.searchResults = []
        vm.openFolderId = nil
        vm.selectedFlat = nil
        vm.selectedSearch = nil
        vm.isVisible = true
        vm.focusTick += 1
        vm.pageClamp()
        scrollAccum = 0
        lastScrollSign = 0
        lastTurnTime = .distantPast
        store.refreshApps()
        if !glass {
            BackgroundRenderer.shared.update(settings: store.settings, screen: screen)
            backgroundView?.image = BackgroundRenderer.shared.image
            dimView?.layer?.backgroundColor =
                NSColor.black.withAlphaComponent(BackgroundRenderer.shared.isDark ? 0.28 : 0.12).cgColor
        }
        installMonitors()
    }

    func hide() {
        guard vm.isVisible else { return }
        removeMonitors()
        vm.cancelDrag()
        lastPage = vm.page
        lastClosedAt = Date()
        vm.isVisible = false
        vm.searchText = ""
        vm.openFolderId = nil
        vm.selectedFlat = nil
        window?.orderOut(nil)
        NSApp.presentationOptions = []
    }

    private func makeWindow() -> OverlayWindow {
        let win = OverlayWindow(contentRect: .zero, styleMask: .borderless,
                                backing: .buffered, defer: false)
        win.isOpaque = false
        win.backgroundColor = .clear
        win.hasShadow = false
        win.level = .screenSaver
        win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        win.isReleasedWhenClosed = false
        win.acceptsMouseMovedEvents = true

        // 背景层放在 AppKit 视图树里，避免 SwiftUI 图层合成把背景顶到前景之上
        let container = NSView(frame: .zero)
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.black.cgColor
        containerView = container

        let glass = NSVisualEffectView(frame: .zero)
        glass.material = .hudWindow
        glass.blendingMode = .behindWindow
        glass.state = .active
        glass.autoresizingMask = [.width, .height]
        glass.isHidden = true
        container.addSubview(glass)
        glassView = glass

        let imageView = NSImageView(frame: .zero)
        imageView.imageScaling = .scaleAxesIndependently
        imageView.imageAlignment = .alignCenter
        imageView.autoresizingMask = [.width, .height]
        container.addSubview(imageView)
        backgroundView = imageView

        let dim = NSView(frame: .zero)
        dim.wantsLayer = true
        dim.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.25).cgColor
        dim.autoresizingMask = [.width, .height]
        container.addSubview(dim)
        dimView = dim

        let host = NSHostingView(rootView: LaunchpadView())
        host.frame = .zero
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)

        win.contentView = container

        BackgroundRenderer.shared.onUpdate = { [weak self] image, isDark in
            self?.backgroundView?.image = image
            self?.dimView?.layer?.backgroundColor =
                NSColor.black.withAlphaComponent(isDark ? 0.28 : 0.12).cgColor
        }
        return win
    }

    func currentScreen() -> NSScreen {
        if let win = window, let screen = win.screen { return screen }
        return targetScreen()
    }

    private func targetScreen() -> NSScreen {
        switch store.settings.displayMode {
        case .main:
            return NSScreen.main ?? NSScreen.screens[0]
        case .cursor:
            let mouse = NSEvent.mouseLocation
            return NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        case .dock:
            return dockScreen() ?? NSScreen.main ?? NSScreen.screens[0]
        case .active:
            return activeScreen() ?? NSScreen.main ?? NSScreen.screens[0]
        }
    }

    /// 当前激活 App 窗口所在的屏幕。
    private func activeScreen() -> NSScreen? {
        guard let front = NSWorkspace.shared.frontmostApplication,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        let pid = front.processIdentifier
        for info in list {
            guard let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t, ownerPID == pid,
                  let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let flipped = CGPoint(x: center.x, y: (NSScreen.screens.first?.frame.maxY ?? 0) - center.y)
            if let screen = NSScreen.screens.first(where: { $0.frame.contains(flipped) }) { return screen }
        }
        return nil
    }

    private func dockScreen() -> NSScreen? {
        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] else {
            return nil
        }
        for info in list {
            guard let owner = info[kCGWindowOwnerName as String] as? String, owner == "Dock",
                  let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let flipped = CGPoint(x: center.x, y: (NSScreen.screens.first?.frame.maxY ?? 0) - center.y)
            if let screen = NSScreen.screens.first(where: { $0.frame.contains(flipped) }) { return screen }
        }
        return nil
    }

    // MARK: - Event monitors

    private func installMonitors() {
        removeMonitors()
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            self?.handleKey(event) ?? event
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { [weak self] event in
            self?.handleScroll(event)
            return event
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .magnify, handler: { [weak self] event in
            self?.handleMagnify(event)
            return event
        }) { monitors.append(m) }
    }

    private func removeMonitors() {
        for m in monitors { NSEvent.removeMonitor(m) }
        monitors.removeAll()
        scrollAccum = 0
        lastScrollSign = 0
        lastTurnTime = .distantPast
        magnifyAccum = 0
    }

    private func handleScroll(_ event: NSEvent) {
        guard vm.openFolderId == nil, vm.searchText.isEmpty else { return }

        // 惯性滚动不参与翻页：一次滑动只翻一页，避免连翻好几页
        if !event.momentumPhase.isEmpty { return }
        if event.phase.contains(.ended) || event.phase.contains(.cancelled) {
            scrollAccum = 0
            lastScrollSign = 0
            return
        }

        let now = Date()
        // 刚翻完页的短暂冷却，防止同一手势的尾巴再触发一次
        if now.timeIntervalSince(lastTurnTime) < 0.18 {
            scrollAccum = 0
            return
        }
        // 手势中断超过 0.25s 视为新手势
        if now.timeIntervalSince(lastScrollTime) > 0.25 {
            scrollAccum = 0
            lastScrollSign = 0
        }
        lastScrollTime = now

        var delta = event.scrollingDeltaX
        if abs(delta) < 0.01 { delta = event.scrollingDeltaY }   // 竖向滚动/普通滚轮也能翻页
        guard abs(delta) > 0.01 else { return }

        // 方向反转时重新累计，来回搓不会误翻
        let sign: Int = delta > 0 ? 1 : -1
        if sign != lastScrollSign {
            scrollAccum = 0
            lastScrollSign = sign
        }
        scrollAccum += abs(delta)

        // 触控板：约 50pt 行程即翻页；普通滚轮：一格就翻
        let threshold: CGFloat = event.hasPreciseScrollingDeltas ? 50 : 0.5
        guard scrollAccum >= threshold else { return }

        let forward = store.settings.invertSwipe ? sign < 0 : sign > 0
        vm.setPage(vm.page + (forward ? 1 : -1))
        scrollAccum = 0
        lastTurnTime = now
    }

    private func handleMagnify(_ event: NSEvent) {
        magnifyAccum += event.magnification
        if magnifyAccum < -0.22 {
            magnifyAccum = 0
            hide()
        } else if magnifyAccum > 0.3 {
            magnifyAccum = 0
        }
    }

    // MARK: - Keyboard

    private func handleKey(_ event: NSEvent) -> NSEvent? {
        let vm = self.vm
        switch event.keyCode {
        case 53: // esc
            if !vm.searchText.isEmpty { vm.searchText = ""; return nil }
            if vm.openFolderId != nil {
                vm.openFolderId = nil
                vm.focusTick += 1
                return nil
            }
            hide()
            return nil
        case 118: // F4：启动台已打开时再按一次即关闭
            if store.settings.useF4 { hide(); return nil }
            return event
        case 36, 76: // return
            if vm.openFolderId != nil { return event }
            activateSelection()
            return nil
        case 123: moveSelection(dx: -1, dy: 0); return nil
        case 124: moveSelection(dx: 1, dy: 0); return nil
        case 125: moveSelection(dx: 0, dy: 1); return nil
        case 126: moveSelection(dx: 0, dy: -1); return nil
        default:
            break
        }
        if event.modifierFlags.contains(.command) || event.modifierFlags.contains(.control) {
            return event
        }
        return event
    }

    private func moveSelection(dx: Int, dy: Int) {
        let settings = store.settings
        let cols = max(1, settings.cols)
        let rows = max(1, settings.rows)

        if !vm.searchText.isEmpty {
            let count = vm.searchResults.count
            guard count > 0 else { return }
            let current = vm.selectedSearch ?? 0
            var next = current + dx + dy * cols
            next = min(max(next, 0), count - 1)
            vm.selectedSearch = next
            return
        }

        guard vm.openFolderId == nil else { return }
        let capacity = cols * rows
        let current = vm.selectedFlat ?? vm.page * capacity
        var page = current / capacity
        var index = current % capacity
        var col = index % cols
        var row = index / cols

        if dx != 0 {
            col += dx
            if col < 0 {
                if page > 0 { page -= 1; col = cols - 1 } else { col = 0 }
            } else if col >= cols {
                if page < store.pageCount - 1 { page += 1; col = 0 } else { col = cols - 1 }
            }
        }
        if dy != 0 {
            row = min(max(row + dy, 0), rows - 1)
        }
        index = row * cols + col
        vm.selectedFlat = page * capacity + index
        if page != vm.page { vm.setPage(page) }
    }

    private func activateSelection() {
        if !vm.searchText.isEmpty {
            let results = vm.searchResults
            guard !results.isEmpty else { return }
            let index = min(max(vm.selectedSearch ?? 0, 0), results.count - 1)
            if store.launch(results[index].id) { hide() }
            return
        }
        guard let flat = vm.selectedFlat else { return }
        guard let slot = store.slot(atFlat: flat) else { return }
        switch slot {
        case .app(let id):
            if store.launch(id) { hide() }
        case .folder(let fid):
            vm.openFolderId = fid
        }
    }
}

// MARK: - Settings window

final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    func show() {
        if let win = window {
            win.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 620),
                           styleMask: [.titled, .closable, .miniaturizable, .resizable],
                           backing: .buffered, defer: false)
        win.title = L10n.t("set.title")
        win.isReleasedWhenClosed = false
        win.delegate = self
        win.center()
        let host = NSHostingView(rootView: SettingsView())
        host.frame = win.contentView?.bounds ?? .zero
        host.autoresizingMask = [.width, .height]
        win.contentView = host
        window = win
        win.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func windowWillClose(_ notification: Notification) {
        // keep the window object for reuse
    }
}
