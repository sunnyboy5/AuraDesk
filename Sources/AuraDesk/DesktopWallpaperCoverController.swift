import AppKit
import CoreGraphics
import Darwin

// MARK: - 壁纸读取

/// 当前桌面的壁纸画面、缩放方式与底色
struct DesktopWallpaperSpec {
    enum Placement {
        case crop
        case fit
        case stretch
    }

    let image: NSImage
    let placement: Placement
    let fillColor: NSColor
}

/// 解析系统壁纸设置，拿到当前屏幕实际显示的桌面画面。
///
/// macOS 14+ 的壁纸配置保存在 `~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`：
/// 静态图片壁纸可以直接解析出图片文件；若文件已被删除或属于动态壁纸，则回退到系统默认桌面画面。
enum DesktopWallpaperProvider {

    static let storeDirectoryURL: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/com.apple.wallpaper/Store", isDirectory: true)

    private static let indexURL = storeDirectoryURL.appendingPathComponent("Index.plist")

    private static let defaultDesktopCandidates: [String] = [
        "/System/Library/CoreServices/DefaultDesktop.heic",
        "/System/Library/CoreServices/DefaultDesktop.jpg",
        "/System/Library/CoreServices/DefaultDesktop.png",
    ]

    static func spec(for screen: NSScreen) -> DesktopWallpaperSpec {
        if let spec = specFromStore(for: screen) {
            return spec
        }
        // 旧系统或壁纸索引无法解析时，尝试 NSWorkspace 提供的桌面图片
        if let url = NSWorkspace.shared.desktopImageURL(for: screen),
           FileManager.default.fileExists(atPath: url.path),
           let image = NSImage(contentsOf: url) {
            return DesktopWallpaperSpec(image: image, placement: .crop, fillColor: .black)
        }
        // 最后回退到系统默认桌面（例如用户删除了原壁纸文件后系统自带的兜底画面）
        for path in defaultDesktopCandidates {
            if let image = NSImage(contentsOfFile: path) {
                return DesktopWallpaperSpec(image: image, placement: .crop, fillColor: .black)
            }
        }
        return DesktopWallpaperSpec(
            image: NSImage(size: NSSize(width: 1, height: 1)),
            placement: .crop,
            fillColor: .windowBackgroundColor
        )
    }

    // MARK: - 读取 Index.plist

    private static func specFromStore(for screen: NSScreen) -> DesktopWallpaperSpec? {
        guard let root = readIndex(),
              let uuid = displayUUID(for: screen) else {
            return nil
        }

        var contents: [[String: Any]] = []
        if let displays = root["Displays"] as? [String: Any],
           let display = displays[uuid] as? [String: Any],
           let desktop = display["Desktop"] as? [String: Any],
           let content = desktop["Content"] as? [String: Any] {
            contents.append(content)
        }
        if let systemDefault = root["SystemDefault"] as? [String: Any],
           let desktop = systemDefault["Desktop"] as? [String: Any],
           let content = desktop["Content"] as? [String: Any] {
            contents.append(content)
        }

        for content in contents {
            if let result = spec(fromContent: content) {
                return result
            }
        }
        return nil
    }

    private static func readIndex() -> [String: Any]? {
        guard let data = try? Data(contentsOf: indexURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        return plist
    }

    private static func spec(fromContent content: [String: Any]) -> DesktopWallpaperSpec? {
        guard let choices = content["Choices"] as? [[String: Any]] else { return nil }

        let placement = parsePlacement(from: content["EncodedOptionValues"])
        let fillColor = parseFillColor(from: content["EncodedOptionValues"])

        for choice in choices {
            guard let data = choice["Configuration"] as? Data,
                  let config = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
                  let urlValue = config["url"],
                  let url = resolveFileURL(from: urlValue),
                  FileManager.default.fileExists(atPath: url.path),
                  let image = NSImage(contentsOf: url) else {
                continue
            }
            return DesktopWallpaperSpec(image: image, placement: placement, fillColor: fillColor)
        }
        return nil
    }

    private static func resolveFileURL(from value: Any) -> URL? {
        if let string = value as? String {
            if string.hasPrefix("file://"), let url = URL(string: string), url.isFileURL {
                return url
            }
            if string.hasPrefix("/") || string.hasPrefix("~") {
                return URL(fileURLWithPath: (string as NSString).expandingTildeInPath)
            }
            return nil
        }
        if let dict = value as? [String: Any] {
            for key in ["relative", "absolute", "url", "path"] {
                if let nested = dict[key], let url = resolveFileURL(from: nested) {
                    return url
                }
            }
        }
        return nil
    }

    private static func parsePlacement(from encoded: Any?) -> DesktopWallpaperSpec.Placement {
        guard let data = encoded as? Data,
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let values = plist["values"] as? [String: Any],
              let placement = values["placement"] as? [String: Any],
              let picker = placement["picker"] as? [String: Any],
              let selected = picker["_0"] as? [String: Any],
              let id = selected["id"] as? String else {
            return .crop
        }
        switch id.lowercased() {
        case "fit":
            return .fit
        case "stretch":
            return .stretch
        default:
            // macOS 默认的“填充屏幕”（Crop）以及平铺/居中均按等比裁切铺满处理
            return .crop
        }
    }

    private static func parseFillColor(from encoded: Any?) -> NSColor {
        guard let data = encoded as? Data,
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let values = plist["values"] as? [String: Any],
              let colorWrapper = values["color"] as? [String: Any],
              let colorDict = colorWrapper["color"] as? [String: Any],
              let first = colorDict["_0"] as? [String: Any],
              let color = first["color"] as? [String: Any],
              let components = color["components"] as? [NSNumber] else {
            return .black
        }
        let comps = components.map { CGFloat($0.doubleValue) }
        if comps.count >= 4 {
            return NSColor(srgbRed: comps[0], green: comps[1], blue: comps[2], alpha: comps[3])
        }
        if comps.count == 3 {
            return NSColor(srgbRed: comps[0], green: comps[1], blue: comps[2], alpha: 1)
        }
        return .black
    }

    private static func displayUUID(for screen: NSScreen) -> String? {
        guard let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        guard let uuid = CGDisplayCreateUUIDFromDisplayID(number.uint32Value)?.takeRetainedValue() else {
            return nil
        }
        return CFUUIDCreateString(nil, uuid) as String
    }
}

// MARK: - 壁纸遮罩层

/// 隐藏系统桌面图标期间铺在桌面层的壁纸遮罩。
///
/// 不修改 Finder 的任何设置：系统桌面图标窗口仍完整存在，遮罩窗口只是盖在图标层上方并设置
/// `ignoresMouseEvents = true`，所有鼠标事件都会穿透到下方真正的 Finder 桌面：
/// - 左键点击：由 Finder 原生处理（激活访达）；
/// - 右键 / Control-点击：由 Finder 原生处理，弹出与系统完全一致的桌面快捷菜单
///   （新建文件夹、显示简介、更改墙纸、使用叠放、排序方式、整理、查看显示选项等）；
/// - 桌面小组件位于更高层级，保持可见与可交互。
@MainActor
final class DesktopWallpaperCoverController {

    private struct Entry {
        let screen: NSScreen
        let panel: DesktopCoverPanel
        let view: DesktopCoverView
    }

    private var entries: [Entry] = []
    private var isActive = false
    private var observers: [NSObjectProtocol] = []
    private var wallpaperSource: DispatchSourceFileSystemObject?
    private var wallpaperFD: Int32 = -1
    private var refreshWork: DispatchWorkItem?

    init() {
        let center = NotificationCenter.default
        observers.append(center.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.rebuildIfNeeded() }
        })
        observers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.scheduleRefresh() }
        })
        startWatchingWallpaperStore()
    }

    deinit {
        refreshWork?.cancel()
        wallpaperSource?.cancel()
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// 仅在“隐藏系统桌面图标”开启期间生效；关闭后立即拆除遮罩，把桌面交还给 Finder。
    func setActive(_ active: Bool) {
        guard active != isActive else { return }
        isActive = active
        if active {
            rebuildPanels()
        } else {
            teardownPanels()
        }
    }

    /// 回到应用时同步一次，避免壁纸被其他方式修改后遮罩画面过时。
    func refreshWallpapers() {
        guard isActive else { return }
        let currentScreens = NSScreen.screens
        guard entries.count == currentScreens.count,
              zip(entries.map(\.screen), currentScreens).allSatisfy({ $0.frame == $1.frame }) else {
            rebuildPanels()
            return
        }
        for entry in entries {
            entry.view.spec = DesktopWallpaperProvider.spec(for: entry.screen)
        }
    }

    private func rebuildIfNeeded() {
        guard isActive else { return }
        rebuildPanels()
    }

    private func scheduleRefresh() {
        guard isActive else { return }
        refreshWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in self?.refreshWallpapers() }
        }
        refreshWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
    }

    private func rebuildPanels() {
        teardownPanels()
        for screen in NSScreen.screens {
            let panel = DesktopCoverPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isFloatingPanel = false
            panel.level = BoxPanel.desktopCoverLevel
            panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            panel.isOpaque = true
            panel.backgroundColor = .black
            panel.hasShadow = false
            panel.isMovableByWindowBackground = false
            panel.hidesOnDeactivate = false
            panel.becomesKeyOnlyIfNeeded = true
            panel.isReleasedWhenClosed = false
            panel.animationBehavior = .none
            // 关键：鼠标事件完全穿透遮罩，由下方真正的 Finder 桌面窗口原生处理
            panel.ignoresMouseEvents = true

            let view = DesktopCoverView(frame: CGRect(origin: .zero, size: screen.frame.size))
            view.autoresizingMask = [.width, .height]
            view.spec = DesktopWallpaperProvider.spec(for: screen)
            panel.contentView = view
            panel.setFrame(screen.frame, display: false)
            panel.orderFrontRegardless()
            entries.append(Entry(screen: screen, panel: panel, view: view))
        }
    }

    private func teardownPanels() {
        for entry in entries {
            entry.panel.orderOut(nil)
            entry.panel.close()
        }
        entries.removeAll()
    }

    // MARK: - 壁纸变化监听

    private func startWatchingWallpaperStore() {
        let directory = DesktopWallpaperProvider.storeDirectoryURL
        let fd = open(directory.path, O_EVTONLY)
        guard fd >= 0 else { return }
        wallpaperFD = fd
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename, .delete, .extend],
            queue: .main
        )
        source.setEventHandler { [weak self] in
            Task { @MainActor in self?.scheduleRefresh() }
        }
        source.setCancelHandler {
            close(fd)
        }
        wallpaperSource = source
        source.resume()
    }
}

private final class DesktopCoverPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override var acceptsFirstResponder: Bool { false }
}

private final class DesktopCoverView: NSView {

    var spec: DesktopWallpaperSpec? {
        didSet { needsDisplay = true }
    }

    override var isOpaque: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let spec = spec else {
            NSColor.black.setFill()
            bounds.fill()
            return
        }

        spec.fillColor.setFill()
        bounds.fill()

        let image = spec.image
        var imageSize = image.size
        // 占位图（1×1 透明图）直接结束
        guard imageSize.width > 1, imageSize.height > 1 else { return }

        let boundsSize = bounds.size
        var targetRect: NSRect
        switch spec.placement {
        case .stretch:
            targetRect = bounds
        case .fit:
            let scale = min(boundsSize.width / imageSize.width, boundsSize.height / imageSize.height)
            let size = NSSize(width: imageSize.width * scale, height: imageSize.height * scale)
            targetRect = NSRect(
                x: (boundsSize.width - size.width) / 2,
                y: (boundsSize.height - size.height) / 2,
                width: size.width,
                height: size.height
            )
        case .crop:
            let scale = max(boundsSize.width / imageSize.width, boundsSize.height / imageSize.height)
            imageSize = NSSize(width: imageSize.width * scale, height: imageSize.height * scale)
            targetRect = NSRect(
                x: (boundsSize.width - imageSize.width) / 2,
                y: (boundsSize.height - imageSize.height) / 2,
                width: imageSize.width,
                height: imageSize.height
            )
        }

        image.draw(
            in: targetRect,
            from: NSRect(origin: .zero, size: image.size),
            operation: .sourceOver,
            fraction: 1.0,
            respectFlipped: false,
            hints: [.interpolation: NSImageInterpolation.high.rawValue]
        )
    }
}
