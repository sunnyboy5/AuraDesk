import AppKit
import AuraDeskCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var store: AppStore!
    private var windowManager: BoxWindowManager!
    private var statusBar: StatusBarController!
    private var settingsController: SettingsWindowController!
    private var desktopWatcher: DesktopWatcher?
    private var desktopInteraction: DesktopInteractionController!

    private var desktopURL: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop", isDirectory: true)
    }

    // MARK: - 生命周期

    func applicationWillFinishLaunching(_ notification: Notification) {
        // 单实例：已有实例运行时直接退出，避免重复接管桌面
        if let bundleID = Bundle.main.bundleIdentifier {
            let others = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
                .filter { $0.processIdentifier != getpid() && !$0.isTerminated }
            if !others.isEmpty {
                exit(0)
            }
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        loadAppIcon()

        store = AppStore()

        // 开机自启状态与系统实际状态保持同步
        let loginEnabled = LoginItem.isEnabled
        if store.state.settings.launchAtLogin != loginEnabled {
            store.updateSettings { $0.launchAtLogin = loginEnabled }
        }

        let settingsActions = SettingsActions(
            setHideDesktopIcons: { [weak self] hidden in self?.setHideDesktopIcons(hidden) ?? false },
            setLaunchAtLogin: { [weak self] enabled in self?.setLaunchAtLogin(enabled) ?? false },
            runAutoOrganize: { [weak self] in self?.runAutoOrganize() },
            addBox: { [weak self] in _ = self?.store.addBox() }
        )
        settingsController = SettingsWindowController(store: store, actions: settingsActions)

        windowManager = BoxWindowManager(store: store)
        windowManager.onRequestOpenSettings = { [weak self] in self?.openSettings() }
        windowManager.onRequestAutoOrganize = { [weak self] in self?.runAutoOrganize() }

        let statusActions = StatusBarController.Actions(
            newBox: { [weak self] in _ = self?.store.addBox() },
            autoOrganize: { [weak self] in self?.runAutoOrganize() },
            toggleDesktopIcons: { [weak self] in self?.toggleDesktopIconsFromStatusBar() },
            openSettings: { [weak self] in self?.openSettings() },
            quit: { NSApp.terminate(nil) }
        )
        statusBar = StatusBarController(store: store, actions: statusActions)

        desktopInteraction = DesktopInteractionController(actions: .init(
            showDesktopIcons: { [weak self] in _ = self?.setHideDesktopIcons(false) },
            autoOrganize: { [weak self] in self?.runAutoOrganize() },
            newFolder: { [weak self] in self?.createDesktopFolder() },
            openDesktop: { [weak self] in self?.openDesktopFolder() }
        ))

        // 首次启动：创建一个收纳盒并打开设置窗口
        if store.isFirstLaunch {
            _ = store.addBox(title: "我的收纳盒")
            store.saveNow()
            DispatchQueue.main.async { [weak self] in
                self?.openSettings()
            }
        } else if ProcessInfo.processInfo.environment["AURADESK_SHOW_SETTINGS"] == "1" {
            // 调试/截图辅助：非首次启动也强制打开设置窗口
            DispatchQueue.main.async { [weak self] in
                self?.openSettings()
            }
        }

        // 恢复上次“隐藏桌面图标”的设置
        if store.state.settings.hideDesktopIcons {
            if store.state.desktopIconsOriginalValue == nil {
                store.setDesktopIconsOriginalValue(DesktopIconsController.currentCreateDesktopVisible())
            }
            _ = DesktopIconsController.writeDesktopIconsVisible(false)
            store.saveNow()
            desktopInteraction.setActive(true)
        }

        let watcher = DesktopWatcher(path: desktopURL.path) { [weak self] in
            self?.handleDesktopChanged()
        }
        watcher.start()
        desktopWatcher = watcher
    }

    func applicationWillTerminate(_ notification: Notification) {
        desktopWatcher?.stop()
        desktopInteraction?.setActive(false)
        store?.saveNow()
        // 退出时恢复系统桌面图标显示状态
        if let store = store,
           store.state.settings.hideDesktopIcons,
           let original = store.state.desktopIconsOriginalValue,
           original {
            _ = DesktopIconsController.writeDesktopIconsVisible(true)
        }
    }

    // MARK: - 设置窗口

    private func openSettings() {
        settingsController.show()
    }

    // MARK: - 桌面图标显示

    private func toggleDesktopIconsFromStatusBar() {
        let target = !store.state.settings.hideDesktopIcons
        if !setHideDesktopIcons(target) {
            showAlert(
                title: target ? "无法隐藏系统桌面图标" : "无法恢复系统桌面图标",
                message: "请确认系统允许 AuraDesk 修改 Finder 偏好设置后重试。"
            )
        }
    }

    @discardableResult
    private func setHideDesktopIcons(_ hidden: Bool) -> Bool {
        if hidden {
            let wasNil = store.state.desktopIconsOriginalValue == nil
            if wasNil {
                let current = DesktopIconsController.currentCreateDesktopVisible()
                store.setDesktopIconsOriginalValue(current)
            }
            guard DesktopIconsController.writeDesktopIconsVisible(false) else {
                if wasNil { store.setDesktopIconsOriginalValue(nil) }
                return false
            }
            store.updateSettings { $0.hideDesktopIcons = true }
            store.saveNow()
            desktopInteraction?.setActive(true)
            return true
        } else {
            let original = store.state.desktopIconsOriginalValue ?? true
            if original {
                guard DesktopIconsController.writeDesktopIconsVisible(true) else { return false }
            }
            store.setDesktopIconsOriginalValue(nil)
            store.updateSettings { $0.hideDesktopIcons = false }
            store.saveNow()
            desktopInteraction?.setActive(false)
            return true
        }
    }

    // MARK: - 桌面右键菜单动作

    private func createDesktopFolder() {
        let fm = FileManager.default
        var url = desktopURL.appendingPathComponent("未命名文件夹", isDirectory: true)
        var index = 2
        while fm.fileExists(atPath: url.path) {
            url = desktopURL.appendingPathComponent("未命名文件夹 \(index)", isDirectory: true)
            index += 1
        }
        do {
            try fm.createDirectory(at: url, withIntermediateDirectories: false)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            showAlert(title: "无法新建文件夹", message: error.localizedDescription)
        }
    }

    private func openDesktopFolder() {
        NSWorkspace.shared.open(desktopURL)
    }

    // MARK: - 开机自启

    private func setLaunchAtLogin(_ enabled: Bool) -> Bool {
        do {
            try LoginItem.setEnabled(enabled)
            store.updateSettings { $0.launchAtLogin = LoginItem.isEnabled }
            return true
        } catch {
            NSLog("AuraDesk: setLaunchAtLogin(\(enabled)) failed: \(error.localizedDescription)")
            store.updateSettings { $0.launchAtLogin = LoginItem.isEnabled }
            return false
        }
    }

    // MARK: - 自动整理桌面

    private func runAutoOrganize() {
        AppActivation.activate()

        let plan: [(category: String, paths: [String])]
        do {
            plan = try AutoOrganizer.buildPlan(desktopURL: desktopURL)
        } catch {
            showAlert(
                title: "无法读取桌面文件夹",
                message: "\(error.localizedDescription)\n\n请前往「系统设置 → 隐私与安全性 → 文件与文件夹」，允许 AuraDesk 访问「桌面文件夹」后再试。"
            )
            return
        }

        let existingPaths = Set(store.state.boxes.flatMap { $0.items.map { $0.path } })
        let filtered = plan
            .map { (category: $0.category, paths: $0.paths.filter { !existingPaths.contains($0) }) }
            .filter { !$0.paths.isEmpty }

        guard !filtered.isEmpty else {
            showAlert(title: "桌面已经很整洁了", message: "没有发现尚未归类的桌面项目。")
            return
        }

        let total = filtered.reduce(0) { $0 + $1.paths.count }
        let summary = filtered.map { "\($0.category)（\($0.paths.count)）" }.joined(separator: "、")
        let confirm = NSAlert()
        confirm.messageText = "自动整理桌面"
        confirm.informativeText = "将为 \(total) 个尚未归类的桌面项目建立 \(filtered.count) 个分组：\(summary)。\n\n只会在 AuraDesk 中创建分组引用，不会移动、重命名或删除任何文件。"
        confirm.addButton(withTitle: "开始整理")
        confirm.addButton(withTitle: "取消")
        guard confirm.runModal() == .alertFirstButtonReturn else { return }

        var newBoxIDs: [UUID] = []
        for group in filtered {
            if let existing = store.state.boxes.first(where: { $0.autoCategory == group.category }) {
                store.addItems(group.paths, to: existing.id)
            } else {
                let title = store.uniqueTitle(base: group.category)
                let id = store.addBox(title: title, autoCategory: group.category)
                store.addItems(group.paths, to: id)
                newBoxIDs.append(id)
            }
        }
        arrangeAutoOrganizedBoxes(newBoxIDs)
        store.saveNow()
    }

    /// 把新生成的分类收纳盒在屏幕上按网格排开，尽量避开已有收纳盒
    private func arrangeAutoOrganizedBoxes(_ ids: [UUID]) {
        guard !ids.isEmpty else { return }
        let screen = NSScreen.main ?? NSScreen.screens.first
        let vf = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let spacing: CGFloat = 20
        let margin: CGFloat = 40
        let idSet = Set(ids)
        let existingFrames = store.state.boxes.filter { !idSet.contains($0.id) }.map { $0.frame }
        var placedFrames: [CGRect] = []

        for id in ids {
            guard let box = store.box(with: id) else { continue }
            let w = CGFloat(box.width)
            let h = CGFloat(box.height)
            let cols = max(1, Int((vf.width - margin * 2 + spacing) / (w + spacing)))
            let stepX = w + spacing
            let stepY = h + spacing

            var chosen: CGRect?
            var fallback: CGRect?
            var fallbackOverlap: CGFloat = .greatestFiniteMagnitude
            var i = 0
            while i < 48 {
                let col = i % cols
                let row = i / cols
                let x = vf.minX + margin + CGFloat(col) * stepX
                let yTop = vf.maxY - margin - h - CGFloat(row) * stepY
                if yTop < vf.minY + 8 { break }
                let candidate = CGRect(x: x, y: yTop, width: w, height: h)
                let occupiedFrames = existingFrames + placedFrames
                let hasOverlap = occupiedFrames.contains { $0.intersects(candidate.insetBy(dx: -4, dy: -4)) }
                if !hasOverlap {
                    chosen = candidate
                    break
                }
                let overlap = occupiedFrames.reduce(CGFloat(0)) { partial, frame in
                    let inter = frame.intersection(candidate)
                    return partial + inter.width * inter.height
                }
                if overlap < fallbackOverlap {
                    fallbackOverlap = overlap
                    fallback = candidate
                }
                i += 1
            }

            let frame = chosen ?? fallback
                ?? CGRect(x: vf.minX + margin, y: vf.maxY - margin - h, width: w, height: h)
            placedFrames.append(frame)
            store.updateBox(id) { b in
                b.x = Double(frame.minX)
                b.y = Double(frame.minY)
            }
        }
    }

    // MARK: - 桌面变化

    private func handleDesktopChanged() {
        store.pruneMissingReferences(requireReadableDesktop: true)
        IconProvider.shared.clearCache()
        windowManager.redrawAll()
    }

    // MARK: - 杂项

    private func loadAppIcon() {
        if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = icon
        }
    }

    private func showAlert(title: String, message: String) {
        AppActivation.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}