import AppKit

/// 桌面交互兜底层。
///
/// 当 AuraDesk 通过 Finder 的 `CreateDesktop=false` 隐藏系统桌面图标后，Finder 会撤掉桌面图标窗口，
/// 系统桌面本身不再接收鼠标事件（左键无法激活访达、右键不再弹出菜单）。
/// 该控制器在每块屏幕的桌面层（系统桌面图标层，低于 AuraDesk 收纳盒）铺设一个透明面板：
/// - 左键点击桌面：激活访达，和系统桌面行为一致；
/// - 右键点击桌面：弹出桌面快捷菜单（新建文件夹、自动整理、打开桌面文件夹、恢复系统桌面图标）。
@MainActor
final class DesktopInteractionController: NSObject {

    struct Actions {
        var showDesktopIcons: () -> Void
        var autoOrganize: () -> Void
        var newFolder: () -> Void
        var openDesktop: () -> Void
    }

    private let actions: Actions
    private var panels: [DesktopInteractionPanel] = []
    private var isActive = false
    private var screenObserver: NSObjectProtocol?

    init(actions: Actions) {
        self.actions = actions
        super.init()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.rebuildIfNeeded() }
        }
    }

    deinit {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
    }

    /// 仅在系统桌面图标被隐藏期间启用；恢复图标后立即拆除透明面板，把桌面交还给 Finder。
    func setActive(_ active: Bool) {
        guard active != isActive else { return }
        isActive = active
        if active {
            rebuildPanels()
        } else {
            teardownPanels()
        }
    }

    private func rebuildIfNeeded() {
        guard isActive else { return }
        rebuildPanels()
    }

    private func rebuildPanels() {
        teardownPanels()
        for screen in NSScreen.screens {
            let panel = DesktopInteractionPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = false
            panel.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.isMovableByWindowBackground = false
            panel.hidesOnDeactivate = false
            panel.becomesKeyOnlyIfNeeded = true
            panel.isReleasedWhenClosed = false
            panel.animationBehavior = .none
            panel.ignoresMouseEvents = false

            let view = DesktopInteractionView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.autoresizingMask = [.width, .height]
            view.onLeftClick = { [weak self] in self?.activateFinder() }
            view.menuProvider = { [weak self] in self?.makeMenu() }
            panel.contentView = view
            panel.setFrame(screen.frame, display: false)
            panel.orderFrontRegardless()
            panels.append(panel)
        }
    }

    private func teardownPanels() {
        for panel in panels {
            panel.orderOut(nil)
            panel.close()
        }
        panels.removeAll()
    }

    private func activateFinder() {
        NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder")
            .first?
            .activate(options: [.activateAllWindows])
    }

    // MARK: - 右键菜单

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(makeItem("新建文件夹", action: #selector(onNewFolder)))
        menu.addItem(makeItem("自动整理桌面…", action: #selector(onAutoOrganize)))
        menu.addItem(makeItem("打开「桌面」文件夹", action: #selector(onOpenDesktop)))
        menu.addItem(.separator())
        menu.addItem(makeItem("显示系统桌面图标", action: #selector(onShowDesktopIcons)))
        return menu
    }

    private func makeItem(_ title: String, action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.isEnabled = true
        return item
    }

    @objc private func onNewFolder() { actions.newFolder() }
    @objc private func onAutoOrganize() { actions.autoOrganize() }
    @objc private func onOpenDesktop() { actions.openDesktop() }
    @objc private func onShowDesktopIcons() { actions.showDesktopIcons() }
}

/// 透明桌面兜底面板：不抢占焦点，只负责接收桌面空白处的鼠标点击。
private final class DesktopInteractionPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class DesktopInteractionView: NSView {
    var onLeftClick: (() -> Void)?
    var menuProvider: (() -> NSMenu?)?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        onLeftClick?()
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let menu = menuProvider?() else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}