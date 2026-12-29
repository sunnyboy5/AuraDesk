import AppKit

/// 桌面层级的无边框面板：始终贴在桌面上、不抢占前台应用，但高于系统桌面图标
final class BoxPanel: NSPanel {

    /// 隐藏桌面图标时的壁纸遮罩层级：盖住 Finder 桌面图标窗口（+0），但低于桌面小组件（+2）
    static var desktopCoverLevel: NSWindow.Level {
        NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    }

    /// 收纳盒层级：高于壁纸遮罩（+1）和桌面小组件（+2），但仍在普通应用窗口之下
    static var desktopLevel: NSWindow.Level {
        NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 3)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override var acceptsFirstResponder: Bool { true }
}