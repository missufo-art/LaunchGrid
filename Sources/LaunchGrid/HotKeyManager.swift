import Foundation
import AppKit
import Carbon.HIToolbox

final class HotKeyManager {
    static let shared = HotKeyManager()

    private var hotKeyRef: EventHotKeyRef?
    private var f4Ref: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private static let signature: OSType = 0x4C475244   // 'LGRD'

    private func installHandlerIfNeeded() {
        guard handlerRef == nil else { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard),
                                      eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, event, _ -> OSStatus in
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                           EventParamType(typeEventHotKeyID), nil,
                                           MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            if status == noErr {
                DispatchQueue.main.async { OverlayController.shared.toggle() }
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventType, nil, &handlerRef)
    }

    func register(_ combo: KeyCombo?) {
        unregister()
        guard let combo = combo else { return }
        installHandlerIfNeeded()

        let hotKeyID = EventHotKeyID(signature: HotKeyManager.signature, id: 1)
        RegisterEventHotKey(combo.keyCode, combo.modifiers, hotKeyID,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }

    func unregister() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }

    /// 注册 F4（keyCode 118）。返回是否注册成功——被系统占用时会失败。
    @discardableResult
    func registerF4(_ enabled: Bool) -> Bool {
        if let ref = f4Ref {
            UnregisterEventHotKey(ref)
            f4Ref = nil
        }
        guard enabled else { return true }
        installHandlerIfNeeded()
        let hotKeyID = EventHotKeyID(signature: HotKeyManager.signature, id: 2)
        let status = RegisterEventHotKey(118, 0, hotKeyID, GetApplicationEventTarget(), 0, &f4Ref)
        if status != noErr { NSLog("LaunchGrid: F4 hotkey registration failed (\(status))") }
        return status == noErr
    }
}

// MARK: - Hot corner

final class HotCornerMonitor {
    static let shared = HotCornerMonitor()

    private var timer: Timer?
    private var corner: HotCorner = .none
    private var insideSince: Date?
    private var cooldownUntil = Date.distantPast

    func configure(_ corner: HotCorner) {
        self.corner = corner
        timer?.invalidate()
        timer = nil
        insideSince = nil
        guard corner != .none else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            self?.check()
        }
        RunLoop.main.add(timer!, forMode: .common)
    }

    private func check() {
        guard corner != .none, !LaunchVM.shared.isVisible else { insideSince = nil; return }
        guard Date() > cooldownUntil else { return }
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let frame = screen?.frame else { return }

        let size: CGFloat = 6
        let rect: CGRect
        switch corner {
        case .topLeft:
            rect = CGRect(x: frame.minX, y: frame.maxY - size, width: size, height: size)
        case .topRight:
            rect = CGRect(x: frame.maxX - size, y: frame.maxY - size, width: size, height: size)
        case .bottomLeft:
            rect = CGRect(x: frame.minX, y: frame.minY, width: size, height: size)
        case .bottomRight:
            rect = CGRect(x: frame.maxX - size, y: frame.minY, width: size, height: size)
        case .none:
            return
        }

        if rect.contains(mouse) {
            if insideSince == nil { insideSince = Date() }
            if let since = insideSince, Date().timeIntervalSince(since) > 0.25 {
                insideSince = nil
                cooldownUntil = Date().addingTimeInterval(1.2)
                OverlayController.shared.show()
            }
        } else {
            insideSince = nil
        }
    }
}
