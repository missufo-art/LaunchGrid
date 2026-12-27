import SwiftUI
import AppKit

struct FolderOverlay: View {
    let metrics: GridMetrics
    let textColor: Color

    @ObservedObject var store = Store.shared
    @ObservedObject var vm = LaunchVM.shared
    @FocusState private var nameFocused: Bool
    @State private var nameText: String = ""

    private var folder: Folder? {
        guard let id = vm.openFolderId else { return nil }
        return store.layout.folders[id]
    }

    private var cols: Int { min(5, max(3, store.settings.cols - 3)) }
    private var cellH: CGFloat { 124 }
    private var visibleRows: CGFloat { 4 }

    private var panelRect: CGRect {
        let width = min(metrics.width * 0.74, 900)
        let height = min(metrics.height - 150, 96 + cellH * visibleRows + 34)
        return CGRect(x: (metrics.width - width) / 2,
                      y: max(70, (metrics.height - height) / 2),
                      width: width, height: height)
    }

    private var cellW: CGFloat { (panelRect.width - 60) / CGFloat(cols) }

    var body: some View {
        let panel = panelRect
        let items = folder?.items ?? []

        ZStack {
            Color.black.opacity(0.38)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onTapGesture { close() }

            VStack(spacing: 0) {
                TextField(L10n.t("folder.name"), text: $nameText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 22, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.primary)
                    .focused($nameFocused)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 26)
                    .padding(.horizontal, 30)
                    .onSubmit { nameFocused = false }
                    .onChange(of: nameText) { _, newValue in
                        guard let id = vm.openFolderId else { return }
                        store.rename(folderId: id, to: newValue)
                    }

                ScrollView(.vertical, showsIndicators: true) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: cols),
                              spacing: 0) {
                        ForEach(items, id: \.self) { appId in
                            itemView(appId, panel: panel)
                        }
                    }
                    .padding(.horizontal, 30)
                    .padding(.top, 18)
                    .padding(.bottom, 10)
                }
                .frame(height: panel.height - 96)
            }
            .frame(width: panel.width, height: panel.height)
            .background(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8)
            )
            .shadow(color: .black.opacity(0.35), radius: 30, y: 14)
            .position(x: panel.midX, y: panel.midY)
        }
        .transition(.opacity)
        .onAppear {
            nameText = folder?.name ?? ""
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { nameFocused = false }
        }
        .onReceive(NotificationCenter.default.publisher(for: .lgFocusFolderName)) { _ in
            nameFocused = true
        }
    }

    // MARK: - Item

    private func itemView(_ appId: String, panel: CGRect) -> some View {
        VStack(spacing: 6) {
            if let info = store.app(appId) {
                Image(nsImage: IconCache.shared.icon(for: info.path))
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 64, height: 64)
                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                Text(info.name)
                    .font(.system(size: 12))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .foregroundColor(.primary)
                    .frame(height: 30, alignment: .top)
            } else {
                Color.clear.frame(width: 64, height: 64)
            }
        }
        .frame(width: cellW, height: cellH)
        .contentShape(Rectangle())
        .onTapGesture {
            guard Date().timeIntervalSince(vm.lastDragEnd) > 0.2 else { return }
            if store.launch(appId) { OverlayController.shared.hide() }
        }
        .contextMenu {
            Button(L10n.t("ctx.hide")) { store.hide(appId) }
            Button(L10n.t("ctx.showInFinder")) { store.revealInFinder(appId) }
        }
        .gesture(
            DragGesture(minimumDistance: 5, coordinateSpace: .named("lp"))
                .onChanged { value in
                    if vm.drag == nil {
                        vm.beginDrag(source: .folder(vm.openFolderId ?? "", appId),
                                     slot: .app(appId),
                                     at: value.location)
                    } else {
                        vm.updateDrag(location: value.location, hideZone: nil, metrics: metrics)
                    }
                }
                .onEnded { value in
                    guard vm.drag != nil else { return }
                    vm.endDrag(location: value.location, hideZone: nil, metrics: metrics, folderPanel: panel)
                }
        )
    }

    private func close() {
        vm.openFolderId = nil
        vm.focusTick += 1
    }
}
