import Foundation
import CoreGraphics

// MARK: - 枚举

public enum ThemeMode: String, Codable, CaseIterable, Sendable {
    case light
    case system
    case dark
}

public enum NameDisplayMode: String, Codable, CaseIterable, Sendable {
    case full
    case hideExtension
}

public enum TitlePosition: String, Codable, CaseIterable, Sendable {
    case top
    case bottom
}

// MARK: - 设置范围

public struct SliderRange: Sendable {
    public let min: Double
    public let max: Double
    public let step: Double
    public let unit: String

    public init(min: Double, max: Double, step: Double, unit: String) {
        self.min = min
        self.max = max
        self.step = step
        self.unit = unit
    }
}

public enum SettingLimits {
    public static let boxBackgroundOpacity = SliderRange(min: 0, max: 100, step: 1, unit: "%")
    public static let boxCornerRadius = SliderRange(min: 0, max: 24, step: 1, unit: "px")
    public static let boxIconSize = SliderRange(min: 28, max: 96, step: 1, unit: "px")
    public static let boxLabelTextSize = SliderRange(min: 9, max: 16, step: 0.5, unit: "pt")
    public static let boxIconGapX = SliderRange(min: 0, max: 32, step: 1, unit: "px")
    public static let boxIconGapY = SliderRange(min: 0, max: 32, step: 1, unit: "px")
    public static let boxFilenameWidth = SliderRange(min: 56, max: 180, step: 1, unit: "px")
    public static let snapThreshold = SliderRange(min: 8, max: 64, step: 1, unit: "px")
}

// MARK: - 应用设置

public struct AppSettings: Codable, Equatable, Sendable {
    /// 设置窗口主题
    public var settingsTheme: ThemeMode = .system
    /// 桌面收纳盒主题
    public var boxTheme: ThemeMode = .system

    // 项目显示
    public var showItemLabels: Bool = true
    public var nameDisplayMode: NameDisplayMode = .hideExtension
    public var doubleClickOpenItems: Bool = true

    // 布局与吸附
    public var boxResizeGridEnabled: Bool = true
    public var snapToEdges: Bool = true
    public var snapThreshold: Double = 16

    // 桌面集成
    public var launchAtLogin: Bool = false
    public var hideDesktopIcons: Bool = false

    // 外观
    public var boxBackgroundOpacity: Double = 70
    public var boxCornerRadius: Double = 14
    public var boxIconSize: Double = 52
    public var boxLabelTextSize: Double = 12
    public var boxIconGapX: Double = 6
    public var boxIconGapY: Double = 8
    public var boxFilenameWidth: Double = 84

    public init() {}

    /// 恢复默认外观参数（主题与桌面集成设置保持不变）
    public mutating func resetAppearance() {
        let defaults = AppSettings()
        boxBackgroundOpacity = defaults.boxBackgroundOpacity
        boxCornerRadius = defaults.boxCornerRadius
        boxIconSize = defaults.boxIconSize
        boxLabelTextSize = defaults.boxLabelTextSize
        boxIconGapX = defaults.boxIconGapX
        boxIconGapY = defaults.boxIconGapY
        boxFilenameWidth = defaults.boxFilenameWidth
        boxTheme = defaults.boxTheme
    }

    /// 将数值夹取到合法范围，避免异常配置撑破布局
    public mutating func sanitize() {
        boxBackgroundOpacity = SettingLimits.boxBackgroundOpacity.clamp(boxBackgroundOpacity)
        boxCornerRadius = SettingLimits.boxCornerRadius.clamp(boxCornerRadius)
        boxIconSize = SettingLimits.boxIconSize.clamp(boxIconSize)
        boxLabelTextSize = SettingLimits.boxLabelTextSize.clamp(boxLabelTextSize)
        boxIconGapX = SettingLimits.boxIconGapX.clamp(boxIconGapX)
        boxIconGapY = SettingLimits.boxIconGapY.clamp(boxIconGapY)
        boxFilenameWidth = SettingLimits.boxFilenameWidth.clamp(boxFilenameWidth)
        snapThreshold = SettingLimits.snapThreshold.clamp(snapThreshold)
    }
}

public extension SliderRange {
    func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return min }
        let clamped = Swift.min(Swift.max(value, min), max)
        if step > 0 {
            let steps = (clamped / step).rounded()
            return Swift.min(Swift.max(steps * step, min), max)
        }
        return clamped
    }
}

// MARK: - 收纳盒数据

public struct BoxItem: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    /// 项目在磁盘上的真实路径（收纳盒只保存引用，不移动文件）
    public var path: String
    public var addedAt: Date

    public init(path: String, id: UUID = UUID(), addedAt: Date = Date()) {
        self.path = path
        self.id = id
        self.addedAt = addedAt
    }
}

public struct BoxModel: Codable, Equatable, Identifiable, Sendable {
    public var id: UUID
    public var title: String
    /// 展开状态下的窗口 frame（Cocoa 屏幕坐标，左下角原点）
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double
    public var items: [BoxItem]

    // 单个收纳盒的交互偏好
    public var locked: Bool = false
    public var autoCollapse: Bool = false
    public var titlePosition: TitlePosition = .top
    /// 鼠标未进入收纳盒时的可见度，0...1
    public var idleVisibility: Double = 1.0

    /// “自动整理桌面”生成该盒时的分类名，便于后续继续归类到同一个盒子
    public var autoCategory: String? = nil

    public init(
        id: UUID = UUID(),
        title: String,
        x: Double,
        y: Double,
        width: Double = 300,
        height: Double = 300,
        items: [BoxItem] = [],
        locked: Bool = false,
        autoCollapse: Bool = false,
        titlePosition: TitlePosition = .top,
        idleVisibility: Double = 1.0,
        autoCategory: String? = nil
    ) {
        self.id = id
        self.title = title
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.items = items
        self.locked = locked
        self.autoCollapse = autoCollapse
        self.titlePosition = titlePosition
        self.idleVisibility = idleVisibility
        self.autoCategory = autoCategory
    }

    public var frame: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    public var cappedIdleVisibility: Double {
        Swift.min(Swift.max(idleVisibility, 0), 1)
    }
}

// MARK: - 持久化状态

public struct AppState: Codable, Equatable, Sendable {
    public var version: Int = 1
    public var settings: AppSettings = AppSettings()
    public var boxes: [BoxModel] = []

    /// 应用隐藏系统桌面图标之前，Finder 的 CreateDesktop 原始值（nil 表示当前未由本应用接管）
    public var desktopIconsOriginalValue: Bool? = nil

    public init() {}
}