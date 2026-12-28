import AppKit
import QuartzCore
import AuraDeskCore

/// 管理单个收纳盒对应的桌面级面板窗口：位置/尺寸同步、自动收起、闲置可见度、外观与交互回调
@MainActor
final class BoxWindowController: NSObject, BoxContentViewDelegate {

    let boxID: UUID
    let store: AppStore
    let panel: BoxPanel
    let rootView: BoxRootView
    weak var manager: BoxWindowManager?

    var content: BoxContentView { rootView.content }

    private var model: BoxModel
    private var settings: AppSettings
    private var isCollapsed = false
    private var hovered = false
    private var isInteracting = false
    private var collapseWork: DispatchWorkItem?

    // MARK: - 生命周期

    init(store: AppStore, box: BoxModel) {
        self.store = store
        self.boxID = box.id
        self.model = box
        self.settings = store.state.settings
        self.panel = BoxPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.rootView = BoxRootView(store: store, box: box, settings: store.state.settings)
        super.init()

        content.delegate = self
        content.onMouseEntered = { [weak self] in self?.handleMouseEntered() }
        content.onMouseExited = { [weak self] in self?.handleMouseExited() }

        panel.isFloatingPanel = false
        panel.level = BoxPanel.desktopLevel
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.acceptsMouseMovedEvents = true
        panel.title = "AuraDesk - \(box.title)"
        panel.contentView = rootView

        applyInitial(box: box, settings: store.state.settings)
        panel.orderFrontRegardless()
    }

    func teardown() {
        cancelCollapseWork()
        content.delegate = nil
        content.onMouseEntered = nil
        content.onMouseExited = nil
        panel.orderOut(nil)
        panel.close()
    }

    // MARK: - 模型同步

    private func applyInitial(box: BoxModel, settings newSettings: AppSettings) {
        settings = newSettings
        content.apply(box: box, settings: newSettings)
        applyAppearance(theme: newSettings.boxTheme)
        panel.title = "AuraDesk - \(box.title)"

        var frame = box.frame
        if !intersectsAnyScreen(frame) {
            let vf = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
                ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
            frame = CGRect(
                x: vf.minX + 72,
                y: vf.maxY - 72 - box.height,
                width: box.width,
                height: box.height
            )
        }
        if box.autoCollapse {
            isCollapsed = true
            content.isCollapsed = true
            panel.setFrame(collapsedFrame(for: box), display: false)
        } else {
            isCollapsed = false
            content.isCollapsed = false
            panel.setFrame(frame, display: false)
        }
        panel.alphaValue = CGFloat(box.cappedIdleVisibility)
        panel.invalidateShadow()
    }

    func applyModel(box: BoxModel, settings newSettings: AppSettings) {
        model = box
        settings = newSettings
        content.apply(box: box, settings: newSettings)
        applyAppearance(theme: newSettings.boxTheme)
        panel.title = "AuraDesk - \(box.title)"

        if isInteracting {
            content.needsDisplay = true
            return
        }

        if !box.autoCollapse && isCollapsed {
            setCollapsedState(false, animated: true)
        } else if isCollapsed {
            let target = collapsedFrame(for: box)
            if !framesNearlyEqual(panel.frame, target) {
                panel.setFrame(target, display: true)
                panel.invalidateShadow()
            }
        } else {
            let target = box.frame
            if !framesNearlyEqual(panel.frame, target) {
                panel.setFrame(target, display: true)
                panel.invalidateShadow()
            }
        }

        if hovered {
            if panel.alphaValue < 0.999 { panel.alphaValue = 1 }
        } else {
            let targetAlpha = CGFloat(box.cappedIdleVisibility)
            if abs(panel.alphaValue - targetAlpha) > 0.001 {
                panel.alphaValue = targetAlpha
            }
        }
        content.needsDisplay = true
    }

    private func applyAppearance(theme: ThemeMode) {
        switch theme {
        case .light:
            panel.appearance = NSAppearance(named: .aqua)
        case .dark:
            panel.appearance = NSAppearance(named: .darkAqua)
        case .system:
            panel.appearance = nil
        }
    }

    private func collapsedFrame(for box: BoxModel) -> CGRect {
        let h = CGFloat(BoxLayoutConstants.headerHeight)
        if box.titlePosition == .top {
            return CGRect(
                x: CGFloat(box.x),
                y: CGFloat(box.y + box.height) - h,
                width: CGFloat(box.width),
                height: h
            )
        }
        return CGRect(x: CGFloat(box.x), y: CGFloat(box.y), width: CGFloat(box.width), height: h)
    }

    private func intersectsAnyScreen(_ frame: CGRect) -> Bool {
        let screens = NSScreen.screens
        if screens.isEmpty { return true }
        return screens.contains { $0.visibleFrame.intersects(frame) }
    }

    private func framesNearlyEqual(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 0.5 && abs(a.minY - b.minY) < 0.5
            && abs(a.width - b.width) < 0.5 && abs(a.height - b.height) < 0.5
    }

    // MARK: - 收起与展开

    private func setCollapsedState(_ collapsed: Bool, animated: Bool) {
        let target = collapsed ? collapsedFrame(for: model) : model.frame
        isCollapsed = collapsed
        content.isCollapsed = collapsed
        content.needsDisplay = true

        if animated {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.2
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                self.panel.animator().setFrame(target, display: true)
            }, completionHandler: { [weak self] in
                Task { @MainActor in
                    self?.panel.invalidateShadow()
                }
            })
        } else {
            panel.setFrame(target, display: true)
            panel.invalidateShadow()
        }
    }

    private func handleMouseEntered() {
        hovered = true
        cancelCollapseWork()
        if panel.alphaValue < 0.999 {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                self.panel.animator().alphaValue = 1
            }
        }
        if isCollapsed {
            setCollapsedState(false, animated: true)
        }
    }

    private func handleMouseExited() {
        hovered = false
        scheduleIdleWork()
    }

    private func cancelCollapseWork() {
        collapseWork?.cancel()
        collapseWork = nil
    }

    private func scheduleIdleWork() {
        cancelCollapseWork()
        let needsIdle = model.autoCollapse || model.cappedIdleVisibility < 0.999
        guard needsIdle else {
            if panel.alphaValue < 0.999 { panel.alphaValue = 1 }
            return
        }
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.applyIdleState() }
        }
        collapseWork = work
        let delay: TimeInterval = model.autoCollapse ? 0.38 : 0.12
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func applyIdleState() {
        guard !hovered, !isInteracting else { return }
        let visibility = CGFloat(model.cappedIdleVisibility)
        if visibility < 0.999 {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.25
                self.panel.animator().alphaValue = visibility
            }
        } else if panel.alphaValue < 0.999 {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                self.panel.animator().alphaValue = 1
            }
        }
        if model.autoCollapse && !isCollapsed {
            setCollapsedState(true, animated: true)
        }
    }

    // MARK: - BoxContentViewDelegate

    func boxContentView(_ view: BoxContentView, otherFramesExcluding boxID: UUID) -> [CGRect] {
        manager?.panelFrames(excluding: boxID) ?? []
    }

    func boxContentViewDidBeginFrameEdit(_ view: BoxContentView) {
        isInteracting = true
        cancelCollapseWork()
    }

    func boxContentViewDidFinishFrameEdit(_ view: BoxContentView) {
        let frame = panel.frame
        let newX = Double(frame.minX)
        var newY = Double(frame.minY)
        var newWidth = Double(frame.width)
        var newHeight = Double(frame.height)
        if isCollapsed {
            newWidth = model.width
            newHeight = model.height
            if model.titlePosition == .top {
                newY = Double(frame.minY + frame.height) - model.height
            } else {
                newY = Double(frame.minY)
            }
        }
        isInteracting = false
        store.updateBox(boxID) { box in
            box.x = newX
            box.y = newY
            box.width = newWidth
            box.height = newHeight
        }
        content.needsDisplay = true
    }

    func boxContentViewRequestRename(_ view: BoxContentView) {
        AppActivation.activate()
        let alert = NSAlert()
        alert.messageText = "重命名收纳盒"
        alert.informativeText = "只修改桌面收纳盒的标题，不会重命名任何文件或文件夹。"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = model.title
        alert.accessoryView = field
        alert.addButton(withTitle: "重命名")
        alert.addButton(withTitle: "取消")
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let name = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != model.title else { return }
        store.updateBox(boxID) { $0.title = name }
    }

    func boxContentViewRequestDeleteBox(_ view: BoxContentView) {
        AppActivation.activate()
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "删除收纳盒「\(model.title)」？"
        alert.informativeText = "只会移除桌面上的分组视图，不会移动、重命名或删除任何文件。收纳盒里的 \(model.items.count) 个项目仍会保留在原来的位置。"
        alert.addButton(withTitle: "删除收纳盒")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        store.deleteBox(boxID)
    }

    func boxContentViewRequestNewBox(_ view: BoxContentView) {
        _ = store.addBox()
    }

    func boxContentViewRequestOpenSettings(_ view: BoxContentView) {
        manager?.onRequestOpenSettings?()
    }

    func boxContentViewRequestAutoOrganize(_ view: BoxContentView) {
        manager?.onRequestAutoOrganize?()
    }

    func boxContentViewRequestUnifyStandardSize(_ view: BoxContentView) {
        manager?.unifyAllBoxSizes(toReference: nil)
    }

    func boxContentViewRequestUnifySizeFromSelf(_ view: BoxContentView) {
        manager?.unifyAllBoxSizes(toReference: boxID)
    }

    func boxContentViewRequestArrangeAll(_ view: BoxContentView) {
        manager?.arrangeAllBoxes(referenceID: boxID)
    }

    func boxContentViewRequestRefresh(_ view: BoxContentView) {
        IconProvider.shared.clearCache()
        store.pruneMissingReferences(requireReadableDesktop: true)
        manager?.redrawAll()
        content.needsDisplay = true
    }

    func boxContentViewRequestRenameItem(_ view: BoxContentView, path: String) {
        AppActivation.activate()
        let oldName = (path as NSString).lastPathComponent
        let alert = NSAlert()
        alert.messageText = "重命名项目"
        alert.informativeText = "将同时重命名桌面上的真实文件或文件夹。"
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = oldName
        alert.accessoryView = field
        alert.addButton(withTitle: "重命名")
        alert.addButton(withTitle: "取消")
        alert.window.initialFirstResponder = field
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        let newName = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty, newName != oldName else { return }
        if newName.contains("/") || newName == "." || newName == ".." {
            showError(title: "名称无效", message: "文件名不能包含 “/”，也不能是 “.” 或 “..”。")
            return
        }
        let directory = (path as NSString).deletingLastPathComponent
        let newPath = (directory as NSString).appendingPathComponent(newName)
        if FileManager.default.fileExists(atPath: newPath) {
            showError(title: "同名项目已存在", message: "该位置已经有一个名为 “\(newName)” 的项目。")
            return
        }
        do {
            try FileManager.default.moveItem(atPath: path, toPath: newPath)
            store.replacePath(old: path, new: newPath)
        } catch {
            showError(title: "无法重命名", message: error.localizedDescription)
        }
    }

    private func showError(title: String, message: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }
}