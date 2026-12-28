import Foundation
import AppKit

extension NSPasteboard.PasteboardType {
    /// 收纳盒内部项目拖拽的自定义类型
    static let auraDeskItem = NSPasteboard.PasteboardType("com.sunnyboy5.auradesk.item")
}

struct DragPayload: Codable {
    let boxID: UUID
    let paths: [String]
}