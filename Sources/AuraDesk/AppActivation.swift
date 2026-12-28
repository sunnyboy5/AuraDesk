import AppKit

/// 菜单栏应用（LSUIElement）弹出窗口、弹窗或菜单时统一走这里激活，
/// 保证设置窗口的控件、开关和菜单栏处于前台激活状态。
@MainActor
enum AppActivation {
    static func activate() {
        NSApp.activate(ignoringOtherApps: true)
        NSRunningApplication.current.activate(options: [.activateAllWindows])
    }
}