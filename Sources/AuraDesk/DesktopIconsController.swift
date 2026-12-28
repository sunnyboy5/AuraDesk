import Foundation
import AppKit

/// 通过 Finder 的 CreateDesktop 偏好显示/隐藏系统桌面图标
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