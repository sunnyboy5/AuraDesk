import Foundation
import AppKit

/// 旧版本 Finder CreateDesktop 偏好的迁移工具。
///
/// v1.0.0/v1.0.1 曾把 `CreateDesktop` 写成 false 来隐藏图标，但这会让 Finder 撤掉桌面图标窗口，
/// 造成桌面空白处左键/右键失去原生响应。v1.0.2 起只负责在升级时把该偏好恢复为可见，
/// 日常隐藏图标改由 `DesktopWallpaperCoverController` 的壁纸遮罩完成。
enum DesktopIconsController {

    /// 当前 Finder 是否显示桌面图标（读取失败时按默认显示处理）
    static func currentCreateDesktopVisible() -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = ["read", "com.apple.finder", "CreateDesktop"]
        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            return true
        }
        guard process.terminationStatus == 0 else { return true }
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        let value = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? ""
        if value == "0" || value == "false" || value == "no" {
            return false
        }
        return true
    }

    /// 写入 Finder 的 CreateDesktop 偏好并重启 Finder 使设置生效
    @discardableResult
    static func writeDesktopIconsVisible(_ visible: Bool) -> Bool {
        let write = Process()
        write.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        write.arguments = ["write", "com.apple.finder", "CreateDesktop", "-bool", visible ? "true" : "false"]
        do {
            try write.run()
            write.waitUntilExit()
        } catch {
            return false
        }
        guard write.terminationStatus == 0 else { return false }

        let kill = Process()
        kill.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        kill.arguments = ["Finder"]
        do {
            try kill.run()
            kill.waitUntilExit()
        } catch {
            // Finder 可能已经退出或不可用，偏好已写入即可
        }
        return true
    }
}