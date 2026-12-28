import AppKit

/// 桌面层级的无边框面板：始终贴在桌面上、不抢占前台应用，但高于系统桌面图标
final class BoxPanel: NSPanel {

    static var desktopLevel: NSWindow.Level {
        // 比 Finder 桌面图标窗口高一层，但仍在普通应用窗口之下
        NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override var acceptsFirstResponder: Bool { true }
}