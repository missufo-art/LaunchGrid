import SwiftUI
import AppKit
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var store = Store.shared
    @State private var f4Failed = false

    var body: some View {
        Form {
            gridSection
            behaviorSection
            appearanceSection
            triggerSection
            displaySection
            systemSection
            sourcesSection
            hiddenSection
            backupSection
            aboutSection
        }
        .formStyle(.grouped)
        .frame(minWidth: 600, minHeight: 560)
    }

    // MARK: - Behavior

    private var behaviorSection: some View {
        Section(L10n.t("set.behavior")) {
            Toggle(L10n.t("set.rememberPage"), isOn: $store.settings.rememberLastPage)
            HStack {
                Text(L10n.t("set.returnHome"))
                Spacer()
                Picker("", selection: $store.settings.returnHomeMinutes) {
                    Text(L10n.t("set.returnHome.off")).tag(0)
                    Text("1").tag(1)
                    Text("5").tag(5)
                    Text("15").tag(15)
                    Text("60").tag(60)
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .disabled(!store.settings.rememberLastPage)
            }
            Toggle(L10n.t("set.windowMode"), isOn: $store.settings.windowMode)
            Toggle(L10n.t("set.glass"), isOn: $store.settings.glassBackground)
        }
    }

    // MARK: - Grid

    private var gridSection: some View {
        Section(L10n.t("set.grid")) {
            HStack {
                Text(L10n.t("set.rows"))
                Slider(value: Binding(get: { Double(store.settings.rows) },
                                       set: { store.settings.rows = Int($0) }),
                       in: 3...9, step: 1)
                Text("\(store.settings.rows)").frame(width: 28, alignment: .trailing)
            }
            HStack {
                Text(L10n.t("set.cols"))
                Slider(value: Binding(get: { Double(store.settings.cols) },
                                       set: { store.settings.cols = Int($0) }),
                       in: 4...12, step: 1)
                Text("\(store.settings.cols)").frame(width: 28, alignment: .trailing)
            }
            HStack {
                Text(L10n.t("set.iconSize"))
                Slider(value: $store.settings.iconSize, in: 44...150, step: 2)
                Text("\(Int(store.settings.iconSize))").frame(width: 36, alignment: .trailing)
            }
            Toggle(L10n.t("set.compact"), isOn: $store.settings.compactPages)
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section(L10n.t("set.appearance")) {
            HStack {
                Text(L10n.t("set.background"))
                Spacer()
                Text(store.settings.backgroundPath.map { URL(fileURLWithPath: $0).lastPathComponent } ?? L10n.t("set.useWallpaper"))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Button(L10n.t("set.choose")) { chooseBackground() }
                if store.settings.backgroundPath != nil {
                    Button(L10n.t("set.useWallpaper")) { store.settings.backgroundPath = nil }
                }
            }
            HStack {
                Text(L10n.t("set.blur"))
                Slider(value: $store.settings.blurRadius, in: 0...120, step: 1)
                Text("\(Int(store.settings.blurRadius))").frame(width: 36, alignment: .trailing)
            }
            HStack {
                Text(L10n.t("set.textColor"))
                Picker("", selection: $store.settings.textColorMode) {
                    ForEach(TextColorMode.allCases, id: \.self) { mode in
                        Text(textColorLabel(mode)).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            Toggle(L10n.t("set.hideDock"), isOn: $store.settings.hideDock)
            Toggle(L10n.t("set.hideSettingsBtn"), isOn: $store.settings.hideSettingsButton)
        }
    }

    private func textColorLabel(_ mode: TextColorMode) -> String {
        switch mode {
        case .auto: return L10n.t("set.auto")
        case .light: return L10n.t("set.light")
        case .dark: return L10n.t("set.dark")
        }
    }

    private func chooseBackground() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            store.settings.backgroundPath = url.path
        }
    }

    // MARK: - Triggers

    private var triggerSection: some View {
        Section(L10n.t("set.trigger")) {
            HStack {
                Text(L10n.t("set.hotkey"))
                Spacer()
                HotKeyRecorder()
                if store.settings.hotKey != nil {
                    Button(L10n.t("set.clear")) { store.settings.hotKey = nil }
                }
            }
            HStack {
                Text(L10n.t("set.hotCorner"))
                Picker("", selection: $store.settings.hotCorner) {
                    ForEach(HotCorner.allCases, id: \.self) { corner in
                        Text(cornerLabel(corner)).tag(corner)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }
            Toggle(L10n.t("set.pinch"), isOn: $store.settings.pinchToOpen)
            Toggle(L10n.t("set.f4"), isOn: Binding(
                get: { store.settings.useF4 },
                set: { newValue in
                    store.settings.useF4 = newValue
                    if newValue && !HotKeyManager.shared.registerF4(true) {
                        store.settings.useF4 = false
                        f4Failed = true
                    }
                }))
            Toggle(L10n.t("set.invertSwipe"), isOn: $store.settings.invertSwipe)
            Toggle(L10n.t("set.blankClose"), isOn: Binding(
                get: { ClickBehavior.blankCloses },
                set: { ClickBehavior.blankCloses = $0 }
            ))
            if f4Failed {
                Text(L10n.t("set.f4.failed"))
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }

    private func cornerLabel(_ corner: HotCorner) -> String {
        switch corner {
        case .none: return L10n.t("set.corner.none")
        case .topLeft: return L10n.t("set.corner.topLeft")
        case .topRight: return L10n.t("set.corner.topRight")
        case .bottomLeft: return L10n.t("set.corner.bottomLeft")
        case .bottomRight: return L10n.t("set.corner.bottomRight")
        }
    }

    // MARK: - Display

    private var displaySection: some View {
        Section(L10n.t("set.display")) {
            Picker("", selection: $store.settings.displayMode) {
                ForEach(DisplayMode.allCases, id: \.self) { mode in
                    Text(displayLabel(mode)).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private func displayLabel(_ mode: DisplayMode) -> String {
        switch mode {
        case .main: return L10n.t("set.display.main")
        case .dock: return L10n.t("set.display.dock")
        case .cursor: return L10n.t("set.display.cursor")
        case .active: return L10n.t("set.display.active")
        }
    }

    // MARK: - System

    private var systemSection: some View {
        Section(L10n.t("set.system")) {
            Toggle(L10n.t("set.launchAtLogin"), isOn: Binding(
                get: { store.settings.launchAtLogin },
                set: { newValue in
                    if AppDelegate.shared?.applyLoginItem(newValue) == true {
                        store.settings.launchAtLogin = newValue
                    } else {
                        store.settings.launchAtLogin = false
                    }
                }))
            Toggle(L10n.t("set.menuBar"), isOn: $store.settings.showInMenuBar)
            Toggle(L10n.t("set.dockIcon"), isOn: $store.settings.showInDock)
            HStack {
                Text(L10n.t("set.language"))
                Picker("", selection: $store.settings.language) {
                    Text(L10n.t("set.lang.auto")).tag("auto")
                    Text("简体中文").tag("zh")
                    Text("English").tag("en")
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
    }

    // MARK: - Sources

    private var sourcesSection: some View {
        Section(L10n.t("set.apps")) {
            HStack {
                Text(L10n.t("set.appsCount"))
                Spacer()
                Text("\(store.apps.count)").foregroundColor(.secondary)
                Button(L10n.t("set.rescan")) {
                    store.refreshApps(force: true)
                }
            }
            ForEach(store.settings.extraScanPaths, id: \.self) { path in
                HStack {
                    Image(systemName: "folder")
                    Text(path).lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button {
                        store.settings.extraScanPaths.removeAll { $0 == path }
                    } label: {
                        Image(systemName: "minus.circle")
                    }
                    .buttonStyle(.borderless)
                }
            }
            Button(L10n.t("set.addPath")) { addScanPath() }
        }
    }

    private func addScanPath() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            let path = url.path
            if !store.settings.extraScanPaths.contains(path) {
                store.settings.extraScanPaths.append(path)
                store.refreshApps(force: true)
            }
        }
    }

    // MARK: - Hidden apps

    private var hiddenSection: some View {
        Section(L10n.t("set.hiddenApps")) {
            if store.layout.hidden.isEmpty {
                Text(L10n.t("set.noHidden")).foregroundColor(.secondary)
            } else {
                ForEach(store.layout.hidden, id: \.self) { id in
                    HStack {
                        if let info = store.app(id) {
                            Image(nsImage: IconCache.shared.icon(for: info.path))
                                .resizable().frame(width: 22, height: 22)
                            Text(info.name)
                        } else {
                            Text(id).foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(L10n.t("set.restore")) { store.unhide(id) }
                    }
                }
            }
        }
    }

    // MARK: - Backup

    private var backupSection: some View {
        Section(L10n.t("set.backup")) {
            HStack {
                Button(L10n.t("set.backupNow")) { store.backup() }
                Button(L10n.t("set.resetLayout")) { store.resetLayout() }
            }
            HStack {
                Button(L10n.t("set.autoClassify")) { store.autoCategorize() }
                if store.lastAutoBackup != nil {
                    Button(L10n.t("set.undoAutoClassify")) { _ = store.undoAutoClassify() }
                }
            }
            HStack {
                Text(L10n.t("ctx.sort"))
                Spacer()
                ForEach([Store.SortMode.name, .added, .recent], id: \.self) { mode in
                    Button(mode.title) { store.sortApps(by: mode) }
                }
            }
            if store.backups.isEmpty {
                Text(L10n.t("set.noBackup")).foregroundColor(.secondary)
            } else {
                ForEach(store.backups, id: \.self) { url in
                    HStack {
                        Image(systemName: "clock.arrow.circlepath")
                        Text(url.deletingPathExtension().lastPathComponent)
                        Spacer()
                        Button(L10n.t("set.restore")) { _ = store.restore(from: url) }
                        Button {
                            store.deleteBackup(url)
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section(L10n.t("set.about")) {
            HStack {
                Text("LaunchGrid")
                Spacer()
                Text("v1.0.0").foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - Hot key recorder

struct HotKeyRecorder: View {
    @ObservedObject var store = Store.shared
    @State private var recording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            if recording { stop() } else { start() }
        } label: {
            Text(recording ? L10n.t("set.record") : (store.settings.hotKey?.display ?? "—"))
                .frame(minWidth: 120)
        }
        .onDisappear { stop() }
    }

    private func start() {
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { stop(); return nil }
            let mods = KeyCombo.carbonModifiers(from: event.modifierFlags)
            if mods == 0 { return nil }   // require at least one modifier
            store.settings.hotKey = KeyCombo(keyCode: UInt32(event.keyCode), modifiers: mods)
            stop()
            return nil
        }
    }

    private func stop() {
        recording = false
        if let m = monitor { NSEvent.removeMonitor(m); monitor = nil }
    }
}
