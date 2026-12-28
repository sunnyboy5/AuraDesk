import AppKit

/// 菜单栏入口：新建收纳盒、自动整理、切换桌面图标、打开设置、退出
@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {

    struct Actions {
        var newBox: () -> Void
        var autoOrganize: () -> Void
        var toggleDesktopIcons: () -> Void
        var openSettings: () -> Void
        var quit: () -> Void
    }

    private let store: AppStore
    private let actions: Actions
    private let statusItem: NSStatusItem

    init(store: AppStore, actions: Actions) {
        self.store = store
        self.actions = actions
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        let image = NSImage(systemSymbolName: "shippingbox", accessibilityDescription: "AuraDesk")
        image?.isTemplate = true
        statusItem.button?.image = image
        statusItem.button?.toolTip = "AuraDesk — 把桌面收进一团光里"

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        rebuildMenu(menu)
    }

    private func rebuildMenu(_ menu: NSMenu) {
        menu.removeAllItems()

        let newBox = NSMenuItem(title: "新建收纳盒", action: #selector(onNewBox), keyEquivalent: "")
        newBox.target = self
        menu.addItem(newBox)

        let organize = NSMenuItem(title: "自动整理桌面…", action: #selector(onAutoOrganize), keyEquivalent: "")
        organize.target = self
        menu.addItem(organize)

        menu.addItem(.separator())

        let icons = NSMenuItem(title: "显示系统桌面图标", action: #selector(onToggleIcons), keyEquivalent: "")
        icons.target = self
        icons.state = store.state.settings.hideDesktopIcons ? .off : .on
        menu.addItem(icons)

        menu.addItem(.separator())

        let settings = NSMenuItem(title: "打开设置…", action: #selector(onOpenSettings), keyEquivalent: ",")
        settings.keyEquivalentModifierMask = .command
        settings.target = self
        menu.addItem(settings)

        let quit = NSMenuItem(title: "退出 AuraDesk", action: #selector(onQuit), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = .command
        quit.target = self
        menu.addItem(quit)
    }

    @objc private func onNewBox() { actions.newBox() }
    @objc private func onAutoOrganize() { actions.autoOrganize() }
    @objc private func onToggleIcons() { actions.toggleDesktopIcons() }
    @objc private func onOpenSettings() { actions.openSettings() }
    @objc private func onQuit() { actions.quit() }
}