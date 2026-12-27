import SwiftUI
import AppKit

struct LaunchpadView: View {
    @ObservedObject var store = Store.shared
    @ObservedObject var vm = LaunchVM.shared
    @ObservedObject var bg = BackgroundRenderer.shared
    @FocusState private var searchFocused: Bool

    /// 调试用：--skip=bg,pages,search,dots,menu
    static var debugSkip: Set<String> = {
        guard let arg = CommandLine.arguments.first(where: { $0.hasPrefix("--skip=") }) else { return [] }
        return Set(arg.replacingOccurrences(of: "--skip=", with: "").split(separator: ",").map(String.init))
    }()

    var body: some View {
        GeometryReader { geo in
            let metrics = GridMetrics(size: geo.size, settings: store.settings)
            ZStack {
                if vm.searchText.isEmpty {
                    if !LaunchpadView.debugSkip.contains("pages") { pages(geo: geo, metrics: metrics) }
                } else {
                    searchGrid(metrics: metrics)
                }

                if !LaunchpadView.debugSkip.contains("search") {
                    searchBar
                        .frame(maxHeight: .infinity, alignment: .top)
                        .padding(.top, 26)
                }

                if !LaunchpadView.debugSkip.contains("dots") {
                    pageDots
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 26)
                }

                if vm.openFolderId != nil {
                    FolderOverlay(metrics: metrics, textColor: textColor)
                }

                if let drag = vm.drag, showsHideZone(for: drag) {
                    hideZone(metrics: metrics, active: drag.overHideZone)
                }

                if let drag = vm.drag {
                    DragGhost(slot: drag.slot, location: drag.location, metrics: metrics)
                }

                if let toast = vm.toast {
                    Text(toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.white)
                        .padding(.horizontal, 16).padding(.vertical, 9)
                        .background(Capsule().fill(Color.black.opacity(0.55)))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 74)
                        .transition(.opacity)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
            .coordinateSpace(name: "lp")
            .lgDebugContextMenu(skip: LaunchpadView.debugSkip.contains("menu")) { backgroundMenu }
            .onAppear {
                BackgroundRenderer.shared.update(settings: store.settings,
                                                 screen: OverlayController.shared.currentScreen())
                searchFocused = true
                vm.pageClamp()
            }
            .onChange(of: vm.focusTick) { _, _ in searchFocused = true }
            .onChange(of: vm.openFolderId) { _, _ in
                if vm.openFolderId == nil { searchFocused = true }
            }
            .onChange(of: vm.searchText) { _, newValue in
                vm.searchResults = store.search(newValue)
                vm.selectedSearch = vm.searchResults.isEmpty ? nil : 0
            }
            .onChange(of: store.pageCount) { _, _ in vm.pageClamp() }
            .onChange(of: store.settings.backgroundPath) { _, _ in
                BackgroundRenderer.shared.update(settings: store.settings,
                                                 screen: OverlayController.shared.currentScreen())
            }
            .onChange(of: store.settings.blurRadius) { _, _ in
                BackgroundRenderer.shared.update(settings: store.settings,
                                                 screen: OverlayController.shared.currentScreen())
            }
        }
        .ignoresSafeArea()
    }

    // MARK: - Colors

    var textColor: Color {
        switch store.settings.textColorMode {
        case .light: return .white
        case .dark: return .black
        case .auto: return bg.isDark ? .white : .black
        }
    }

    // MARK: - Background (由 AppKit 层绘制，见 OverlayController)

    // MARK: - Search bar

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
                .font(.system(size: 14, weight: .medium))
            TextField(L10n.t("search.placeholder"), text: $vm.searchText)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($searchFocused)
                .frame(width: 230)
            if !vm.searchText.isEmpty {
                Button {
                    vm.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            if !store.settings.hideSettingsButton {
                Button {
                    SettingsWindowController.shared.show()
                } label: {
                    Image(systemName: "gearshape")
                        .foregroundColor(.secondary)
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .help(L10n.t("settings"))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(
            Capsule().fill(.ultraThinMaterial)
        )
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5))
        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
    }

    // MARK: - Pages

    private func pages(geo: GeometryProxy, metrics: GridMetrics) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<store.pageCount, id: \.self) { p in
                GridPageView(page: p, metrics: metrics, textColor: textColor)
                    .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .frame(width: geo.size.width, height: geo.size.height, alignment: .leading)
        .offset(x: -CGFloat(vm.page) * geo.size.width)
        .animation(.interpolatingSpring(stiffness: 380, damping: 36), value: vm.page)
        .gesture(gridDragGesture(metrics: metrics))
        .onTapGesture(count: 1, coordinateSpace: .named("lp")) { location in
            handleBlankTap(location, metrics: metrics)
        }
    }

    private func searchGrid(metrics: GridMetrics) -> some View {
        SearchGridView(metrics: metrics, textColor: textColor)
            .gesture(gridDragGesture(metrics: metrics))
            .onTapGesture(count: 1, coordinateSpace: .named("lp")) { location in
                handleBlankTap(location, metrics: metrics)
            }
    }

    // MARK: - 空白处单击关闭

    /// 点在图标以外的空白处 → 关闭启动台。
    private func handleBlankTap(_ point: CGPoint, metrics: GridMetrics) {
        guard ClickBehavior.blankCloses else { return }
        guard vm.openFolderId == nil, vm.drag == nil else { return }
        guard Date().timeIntervalSince(vm.lastDragEnd) > 0.25 else { return }
        guard isBlank(point, metrics: metrics) else { return }
        OverlayController.shared.hide()
    }

    func isBlank(_ point: CGPoint, metrics: GridMetrics) -> Bool {
        // 搜索栏与页码点区域不算空白
        if CGRect(x: metrics.width / 2 - 200, y: 8, width: 400, height: 74).contains(point) { return false }
        if CGRect(x: metrics.width / 2 - 150, y: metrics.height - 60, width: 300, height: 46).contains(point) { return false }

        if vm.searchText.isEmpty {
            for i in 0..<metrics.capacity {
                let flat = vm.page * metrics.capacity + i
                guard store.slot(atFlat: flat) != nil else { continue }
                if metrics.cellRect(row: i / metrics.cols, col: i % metrics.cols).contains(point) { return false }
            }
        } else {
            let count = min(vm.searchResults.count, metrics.capacity)
            for i in 0..<count {
                if metrics.cellRect(row: i / metrics.cols, col: i % metrics.cols).contains(point) { return false }
            }
        }
        return true
    }

    private func gridDragGesture(metrics: GridMetrics) -> some Gesture {
        DragGesture(minimumDistance: 5, coordinateSpace: .named("lp"))
            .onChanged { value in
                if vm.drag == nil {
                    guard vm.searchText.isEmpty, vm.openFolderId == nil else { return }
                    guard let index = metrics.flatIndex(at: value.startLocation) else { return }
                    let flat = vm.page * metrics.capacity + index
                    guard let slot = store.slot(atFlat: flat) else { return }
                    vm.beginDrag(source: .grid(flat), slot: slot, at: value.location)
                    return
                }
                vm.updateDrag(location: value.location, hideZone: hideZoneRect(metrics), metrics: metrics)
            }
            .onEnded { value in
                guard vm.drag != nil else { return }
                vm.endDrag(location: value.location,
                           hideZone: hideZoneRect(metrics),
                           metrics: metrics,
                           folderPanel: nil)
            }
    }

    // MARK: - Hide zone

    private func hideZoneRect(_ metrics: GridMetrics) -> CGRect {
        CGRect(x: metrics.width - 250, y: 20, width: 210, height: 82)
    }

    private func showsHideZone(for drag: DragState) -> Bool {
        if case .app = drag.slot { return true }
        if case .folder = drag.source { return true }
        return false
    }

    private func hideZone(metrics: GridMetrics, active: Bool) -> some View {
        let rect = hideZoneRect(metrics)
        return HStack(spacing: 8) {
            Image(systemName: "eye.slash")
            Text(L10n.t("drag.hide"))
                .font(.system(size: 13, weight: .medium))
        }
        .foregroundColor(.white)
        .frame(width: rect.width, height: rect.height)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(active ? Color.red.opacity(0.75) : Color.black.opacity(0.35))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(active ? 0.9 : 0.3), lineWidth: 1)
        )
        .position(x: rect.midX, y: rect.midY)
        .animation(.easeOut(duration: 0.15), value: active)
    }

    // MARK: - Page dots

    private var pageDots: some View {
        HStack(spacing: 9) {
            if vm.searchText.isEmpty && store.pageCount > 1 {
                ForEach(0..<store.pageCount, id: \.self) { p in
                    Circle()
                        .fill(Color.white.opacity(p == vm.page ? 0.95 : 0.35))
                        .frame(width: 7, height: 7)
                        .onTapGesture { vm.setPage(p) }
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: - Context menu

    @ViewBuilder
    private var backgroundMenu: some View {
        Button(L10n.t("ctx.autoClassify")) {
            store.autoCategorize()
            vm.showToast(L10n.t("set.autoClassifyDone"))
        }
        Menu(L10n.t("ctx.sort")) {
            ForEach([Store.SortMode.name, .added, .recent], id: \.self) { mode in
                Button(mode.title) {
                    store.sortApps(by: mode)
                    vm.showToast(L10n.t("sort.done"))
                }
            }
        }
        Button(L10n.t("ctx.compact")) { store.compactNow() }
        Button(L10n.t("ctx.refresh")) { store.refreshApps(force: true) }
        Divider()
        Button(L10n.t("ctx.backup")) { store.backup(); vm.showToast(L10n.t("set.backupDone")) }
        Button(L10n.t("ctx.reset")) { store.resetLayout(); vm.showToast(L10n.t("set.resetDone")) }
        Divider()
        Button(L10n.t("settings")) { SettingsWindowController.shared.show() }
        Button(L10n.t("menu.quit")) { NSApp.terminate(nil) }
    }
}

// MARK: - Grid page

struct GridPageView: View {
    let page: Int
    let metrics: GridMetrics
    let textColor: Color

    @ObservedObject var store = Store.shared
    @ObservedObject var vm = LaunchVM.shared

    var body: some View {
        ZStack {
            ForEach(0..<metrics.capacity, id: \.self) { i in
                let flat = page * metrics.capacity + i
                let slot = store.slot(atFlat: flat)
                let isTarget = vm.drag?.targetFlat == flat
                let canCombine = isTarget && vm.combineReady
                CellView(slot: slot,
                         flatIndex: flat,
                         isSelected: vm.selectedFlat == flat,
                         highlight: isTarget,
                         combineHighlight: canCombine,
                         iconSize: metrics.iconSize(setting: store.settings.iconSize),
                         textColor: textColor)
                    .frame(width: metrics.cellW, height: metrics.cellH)
                    .position(metrics.center(row: i / metrics.cols, col: i % metrics.cols))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Search results

struct SearchGridView: View {
    let metrics: GridMetrics
    let textColor: Color

    @ObservedObject var store = Store.shared
    @ObservedObject var vm = LaunchVM.shared

    var body: some View {
        ZStack {
            ForEach(Array(vm.searchResults.enumerated()), id: \.element.id) { index, app in
                let i = index
                if i < metrics.capacity {
                    CellView(slot: .app(app.id),
                             flatIndex: nil,
                             isSelected: vm.selectedSearch == i,
                             highlight: false,
                             combineHighlight: false,
                             iconSize: metrics.iconSize(setting: store.settings.iconSize),
                             textColor: textColor)
                        .frame(width: metrics.cellW, height: metrics.cellH)
                        .position(metrics.center(row: i / metrics.cols, col: i % metrics.cols))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Cell

struct CellView: View {
    let slot: Slot?
    let flatIndex: Int?
    let isSelected: Bool
    let highlight: Bool
    let combineHighlight: Bool
    let iconSize: CGFloat
    let textColor: Color

    @ObservedObject var store = Store.shared
    @ObservedObject var vm = LaunchVM.shared

    var body: some View {
        VStack(spacing: 7) {
            iconView
                .frame(width: iconSize, height: iconSize)
                .opacity(isDraggingSelf ? 0.25 : 1)
            Text(label)
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundColor(textColor)
                .shadow(color: textColor == .white ? .black.opacity(0.55) : .clear, radius: 3)
                .frame(height: 32, alignment: .top)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(combineHighlight ? 0.26 : (highlight ? 0.12 : 0)))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(isSelected ? 0.55 : 0), lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onTapGesture { handleTap() }
        .contextMenu { menu }
    }

    private var isDraggingSelf: Bool {
        guard let drag = vm.drag, let flat = flatIndex else { return false }
        return drag.source == .grid(flat)
    }

    private var label: String {
        switch slot {
        case .app(let id): return store.app(id)?.name ?? ""
        case .folder(let fid): return store.layout.folders[fid]?.name ?? ""
        case .none: return ""
        }
    }

    @ViewBuilder
    private var iconView: some View {
        switch slot {
        case .app(let id):
            if let info = store.app(id) {
                Image(nsImage: IconCache.shared.icon(for: info.path))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .shadow(color: .black.opacity(0.28), radius: 8, y: 4)
            } else {
                Color.clear
            }
        case .folder(let fid):
            FolderIcon(folder: store.layout.folders[fid])
                .shadow(color: .black.opacity(0.28), radius: 8, y: 4)
        case .none:
            Color.clear
        }
    }

    private func handleTap() {
        guard Date().timeIntervalSince(vm.lastDragEnd) > 0.2 else { return }
        guard let slot = slot else {
            // 空格子也算空白处
            guard vm.openFolderId == nil else { return }
            ClickBehavior.closeIfEnabled()
            return
        }
        switch slot {
        case .app(let id):
            if store.launch(id) { OverlayController.shared.hide() }
        case .folder(let fid):
            vm.openFolderId = fid
        }
    }

    @ViewBuilder
    private var menu: some View {
        if let slot = slot {
            switch slot {
            case .app(let id):
                Button(L10n.t("ctx.rename")) { promptRename(appId: id) }
                Button(L10n.t("ctx.showInFinder")) { store.revealInFinder(id) }
                Button(L10n.t("ctx.hide")) { store.hide(id) }
                Divider()
                Button(L10n.t("ctx.uninstall"), role: .destructive) { promptUninstall(appId: id) }
            case .folder(let fid):
                Button(L10n.t("ctx.rename")) {
                    vm.openFolderId = fid
                    NotificationCenter.default.post(name: .lgFocusFolderName, object: nil)
                }
                Button(L10n.t("ctx.dissolve")) { store.dissolve(folderId: fid) }
            }
        }
    }

    private func promptRename(appId: String) {
        guard let info = store.app(appId) else { return }
        let alert = NSAlert()
        alert.messageText = L10n.t("rename.title")
        alert.informativeText = info.alias.isEmpty ? info.name : "\(info.name)  (\(info.alias))"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = info.name
        alert.accessoryView = field
        alert.addButton(withTitle: L10n.t("set.ok"))
        alert.addButton(withTitle: L10n.t("uninstall.cancel"))
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            store.renameApp(appId, to: text == info.name ? nil : (text.isEmpty ? nil : text))
        }
    }

    private func promptUninstall(appId: String) {
        guard let info = store.app(appId) else { return }
        AppUninstaller.confirmAndUninstall(app: info) { ok in
            if ok {
                store.forgetApp(appId)
                vm.showToast(L10n.t("uninstall.done"))
            }
        }
    }
}

// MARK: - Folder icon

struct FolderIcon: View {
    let folder: Folder?
    @ObservedObject private var store = Store.shared

    var body: some View {
        GeometryReader { geo in
            let items = folder?.items.prefix(9) ?? []
            let cols = 3
            let pad = geo.size.width * 0.14
            let cell = (geo.size.width - pad * 2) / CGFloat(cols)
            ZStack {
                RoundedRectangle(cornerRadius: geo.size.width * 0.22, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay(
                        RoundedRectangle(cornerRadius: geo.size.width * 0.22, style: .continuous)
                            .fill(Color.white.opacity(0.14))
                    )
                ForEach(Array(items.enumerated()), id: \.offset) { index, appId in
                    if let info = store.app(appId) {
                        Image(nsImage: IconCache.shared.icon(for: info.path))
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: cell * 0.86, height: cell * 0.86)
                            .position(x: pad + cell * (CGFloat(index % cols) + 0.5),
                                      y: pad + cell * (CGFloat(index / cols) + 0.5))
                    }
                }
            }
        }
    }
}

// MARK: - Drag ghost

struct DragGhost: View {
    let slot: Slot
    let location: CGPoint
    let metrics: GridMetrics

    @ObservedObject var store = Store.shared

    var body: some View {
        let size = metrics.iconSize(setting: store.settings.iconSize)
        Group {
            switch slot {
            case .app(let id):
                if let info = store.app(id) {
                    Image(nsImage: IconCache.shared.icon(for: info.path))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                }
            case .folder(let fid):
                FolderIcon(folder: store.layout.folders[fid])
            }
        }
        .frame(width: size * 1.08, height: size * 1.08)
        .shadow(color: .black.opacity(0.35), radius: 14, y: 8)
        .scaleEffect(1.06)
        .position(location)
        .allowsHitTesting(false)
    }
}

extension Notification.Name {
    static let lgFocusFolderName = Notification.Name("lgFocusFolderName")
}

extension View {
    @ViewBuilder
    func lgDebugContextMenu<M: View>(skip: Bool, @ViewBuilder menu: () -> M) -> some View {
        if skip { self } else { self.contextMenu { menu() } }
    }
}
