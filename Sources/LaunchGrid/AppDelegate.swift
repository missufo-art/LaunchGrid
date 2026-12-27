import Foundation
import AppKit
import ServiceManagement
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    private var statusItem: NSStatusItem?
    private var globalPinchMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)
        NSApp.applicationIconImage = AppIcon.make()

        updateStatusItem()
        updateDockIcon()
        HotKeyManager.shared.register(Store.shared.settings.hotKey)
        HotKeyManager.shared.registerF4(Store.shared.settings.useF4)
        HotCornerMonitor.shared.configure(Store.shared.settings.hotCorner)
        updatePinchMonitor()

        // Show on first launch so the user sees it works immediately.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            if !UserDefaults.standard.bool(forKey: "didShowIntro") {
                UserDefaults.standard.set(true, forKey: "didShowIntro")
                OverlayController.shared.show()
            }
        }
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }

    func updateStatusItem() {
        let show = Store.shared.settings.showInMenuBar
        if !show {
            if let item = statusItem { NSStatusBar.system.removeStatusItem(item) }
            statusItem = nil
            return
        }
        if statusItem != nil { rebuildMenu(); return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.image = NSImage(systemSymbolName: "square.grid.3x3.fill", accessibilityDescription: "LaunchGrid")
        item.button?.image?.isTemplate = true
        statusItem = item
        rebuildMenu()
    }

    private func rebuildMenu() {
        let menu = NSMenu()
        let open = NSMenuItem(title: L10n.t("menu.open"), action: #selector(openLaunchpad), keyEquivalent: "")
        open.target = self
        menu.addItem(open)
        let settings = NSMenuItem(title: L10n.t("menu.settings"), action: #selector(openSettings), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: L10n.t("menu.quit"), action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        statusItem?.menu = menu
    }

    /// 是否在 Dock 里显示图标（默认作为菜单栏常驻应用，不显示）。
    func updateDockIcon() {
        let policy: NSApplication.ActivationPolicy = Store.shared.settings.showInDock ? .regular : .accessory
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
        }
    }

    func updatePinchMonitor() {
        if let m = globalPinchMonitor {
            NSEvent.removeMonitor(m)
            globalPinchMonitor = nil
        }
        guard Store.shared.settings.pinchToOpen else { return }
        var accum: CGFloat = 0
        globalPinchMonitor = NSEvent.addGlobalMonitorForEvents(matching: .magnify) { event in
            accum += event.magnification
            if accum < -0.3 {
                accum = 0
                DispatchQueue.main.async { OverlayController.shared.show() }
            } else if accum > 0.25 {
                accum = 0
            }
        }
    }

    @discardableResult
    func applyLoginItem(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            NSLog("LaunchGrid: login item error: \(error.localizedDescription)")
            return false
        }
    }

    @objc private func openLaunchpad() { OverlayController.shared.show() }
    @objc private func openSettings() { SettingsWindowController.shared.show() }
    @objc private func quitApp() { NSApp.terminate(nil) }
}

// MARK: - Generated app icon

enum AppIcon {
    static func make(size: CGFloat = 512) -> NSImage {
        let image = NSImage(size: NSSize(width: size, height: size))
        image.lockFocus()
        let rect = NSRect(x: 0, y: 0, width: size, height: size)
        let path = NSBezierPath(roundedRect: rect.insetBy(dx: size * 0.04, dy: size * 0.04),
                                xRadius: size * 0.22, yRadius: size * 0.22)
        let gradient = NSGradient(colors: [
            NSColor(calibratedRed: 0.16, green: 0.20, blue: 0.34, alpha: 1),
            NSColor(calibratedRed: 0.05, green: 0.07, blue: 0.14, alpha: 1)
        ])
        gradient?.draw(in: path, angle: -90)

        let cols = 3, rows = 3
        let pad = size * 0.24
        let cell = (size - pad * 2) / CGFloat(cols)
        for r in 0..<rows {
            for c in 0..<cols {
                let rrect = NSRect(x: pad + CGFloat(c) * cell + cell * 0.1,
                                   y: pad + CGFloat(r) * cell + cell * 0.1,
                                   width: cell * 0.8, height: cell * 0.8)
                let p = NSBezierPath(roundedRect: rrect, xRadius: cell * 0.18, yRadius: cell * 0.18)
                let alpha: CGFloat = (r == 1 && c == 1) ? 1.0 : 0.55
                NSColor.white.withAlphaComponent(alpha).setFill()
                p.fill()
            }
        }
        image.unlockFocus()
        return image
    }
}
