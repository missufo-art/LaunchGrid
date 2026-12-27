import Foundation
import SwiftUI

enum DragSource: Equatable {
    case grid(Int)
    case folder(String, String)
}

struct DragState: Equatable {
    var source: DragSource
    var slot: Slot
    var location: CGPoint
    var targetFlat: Int?
    var overHideZone: Bool = false
}

final class LaunchVM: ObservableObject {
    static let shared = LaunchVM()

    @Published var page: Int = 0
    @Published var searchText: String = ""
    @Published var selectedFlat: Int?
    @Published var selectedSearch: Int?
    @Published var openFolderId: String?
    @Published var drag: DragState?
    @Published var combineReady: Bool = false
    @Published var focusTick: Int = 0
    @Published var toast: String?

    var isVisible = false
    var searchResults: [AppInfo] = []

    // drag internals
    private var hoverTarget: Int?
    private var hoverSince = Date()
    private var edgeSide = 0
    private var edgeSince: Date?
    private var timer: Timer?
    var lastDragEnd = Date.distantPast

    func pageClamp() {
        let count = Store.shared.pageCount
        if page >= count { page = max(0, count - 1) }
        if page < 0 { page = 0 }
    }

    func setPage(_ p: Int) {
        let count = Store.shared.pageCount
        page = min(max(p, 0), max(0, count - 1))
    }

    func showToast(_ text: String) {
        toast = text
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            if self.toast == text { self.toast = nil }
        }
    }

    // MARK: - Drag

    func beginDrag(source: DragSource, slot: Slot, at location: CGPoint) {
        drag = DragState(source: source, slot: slot, location: location, targetFlat: nil)
        hoverTarget = nil
        combineReady = false
        edgeSide = 0
        edgeSince = nil
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func updateDrag(location: CGPoint, hideZone: CGRect?, metrics: GridMetrics) {
        guard var d = drag else { return }
        d.location = location
        d.overHideZone = hideZone?.contains(location) ?? false

        if let index = metrics.flatIndex(at: location) {
            d.targetFlat = index
            if hoverTarget != index {
                hoverTarget = index
                hoverSince = Date()
                combineReady = false
            }
        } else {
            d.targetFlat = nil
            hoverTarget = nil
            combineReady = false
        }

        // edge auto page turn
        if location.x < 90 {
            if edgeSide != -1 { edgeSide = -1; edgeSince = Date() }
        } else if location.x > metrics.width - 90 {
            if edgeSide != 1 { edgeSide = 1; edgeSince = Date() }
        } else {
            edgeSide = 0
            edgeSince = nil
        }

        drag = d
    }

    private func tick() {
        guard drag != nil else { return }
        // dwell → folder creation
        if let target = hoverTarget, !combineReady {
            if let slot = Store.shared.slot(atFlat: target), case .app = slot,
               Date().timeIntervalSince(hoverSince) > 0.55 {
                combineReady = true
            }
        }
        // edge page turn
        if edgeSide != 0, let since = edgeSince, Date().timeIntervalSince(since) > 0.6 {
            setPage(page + edgeSide)
            edgeSince = Date()
        }
    }

    func endDrag(location: CGPoint, hideZone: CGRect?, metrics: GridMetrics, folderPanel: CGRect?) {
        timer?.invalidate()
        timer = nil
        defer {
            drag = nil
            combineReady = false
            hoverTarget = nil
            lastDragEnd = Date()
        }
        guard let d = drag else { return }

        if let zone = hideZone, zone.contains(location) {
            if case .grid(let flat) = d.source, case .app(let id) = Store.shared.slot(atFlat: flat) ?? .folder("") {
                Store.shared.hide(id)
                return
            }
            if case .folder(let fid, let aid) = d.source {
                Store.shared.removeFromFolder(folderId: fid, appId: aid, placeOnPage: page)
                _ = aid
                return
            }
            return
        }

        if case .folder(let fid, let aid) = d.source {
            if let panel = folderPanel, panel.contains(location) { return }
            Store.shared.removeFromFolder(folderId: fid, appId: aid, placeOnPage: page)
            return
        }

        guard let target = d.targetFlat ?? metrics.flatIndex(at: location) else { return }
        Store.shared.drop(d.source, onFlat: target, combine: combineReady)
    }

    func cancelDrag() {
        timer?.invalidate()
        timer = nil
        drag = nil
        combineReady = false
        hoverTarget = nil
    }
}

// MARK: - Grid geometry

struct GridMetrics {
    let width: CGFloat
    let height: CGFloat
    let cols: Int
    let rows: Int
    let hPad: CGFloat
    let top: CGFloat
    let cellW: CGFloat
    let cellH: CGFloat

    init(size: CGSize, settings: Settings) {
        width = size.width
        height = size.height
        cols = max(1, settings.cols)
        rows = max(1, settings.rows)
        hPad = max(36, width * 0.07)
        top = 100
        let bottom: CGFloat = 76
        cellW = (width - hPad * 2) / CGFloat(cols)
        cellH = max(40, (height - top - bottom) / CGFloat(rows))
    }

    var capacity: Int { rows * cols }

    func cellRect(row: Int, col: Int) -> CGRect {
        CGRect(x: hPad + CGFloat(col) * cellW, y: top + CGFloat(row) * cellH, width: cellW, height: cellH)
    }

    func center(row: Int, col: Int) -> CGPoint {
        let r = cellRect(row: row, col: col)
        return CGPoint(x: r.midX, y: r.midY)
    }

    /// Flat index for a point in the current page (nil if outside the grid).
    func flatIndex(at point: CGPoint) -> Int? {
        guard point.x >= hPad - cellW * 0.5, point.x <= width - hPad + cellW * 0.5,
              point.y >= top - cellH * 0.5, point.y <= top + cellH * CGFloat(rows) + cellH * 0.5 else { return nil }
        let col = min(max(Int((point.x - hPad) / cellW), 0), cols - 1)
        let row = min(max(Int((point.y - top) / cellH), 0), rows - 1)
        return row * cols + col
    }

    func iconSize(setting: Double) -> CGFloat {
        min(CGFloat(setting), cellW * 0.62, cellH * 0.62)
    }
}

// MARK: - 空白处单击关闭

enum ClickBehavior {
    private static let key = "LaunchGrid.clickBlankToClose"

    /// 默认开启；单独存 UserDefaults，避免改动 Settings 的 Codable 影响已有配置文件。
    static var blankCloses: Bool {
        get {
            let d = UserDefaults.standard
            return d.object(forKey: key) == nil ? true : d.bool(forKey: key)
        }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    static func closeIfEnabled() {
        guard blankCloses else { return }
        OverlayController.shared.hide()
    }
}
