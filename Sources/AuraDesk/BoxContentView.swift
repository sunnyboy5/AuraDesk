import AppKit
import AuraDeskCore

@MainActor
protocol BoxContentViewDelegate: AnyObject {
    func boxContentView(_ view: BoxContentView, otherFramesExcluding boxID: UUID) -> [CGRect]
    func boxContentViewDidBeginFrameEdit(_ view: BoxContentView)
    func boxContentViewDidFinishFrameEdit(_ view: BoxContentView)
    func boxContentViewRequestRename(_ view: BoxContentView)
    func boxContentViewRequestDeleteBox(_ view: BoxContentView)
    func boxContentViewRequestNewBox(_ view: BoxContentView)
    func boxContentViewRequestOpenSettings(_ view: BoxContentView)
    func boxContentViewRequestRefresh(_ view: BoxContentView)
    func boxContentViewRequestAutoOrganize(_ view: BoxContentView)
    func boxContentViewRequestUnifyStandardSize(_ view: BoxContentView)
    func boxContentViewRequestUnifySizeFromSelf(_ view: BoxContentView)
    func boxContentViewRequestArrangeAll(_ view: BoxContentView)
    func boxContentViewRequestRenameItem(_ view: BoxContentView, path: String)
}

/// 单个收纳盒的内容画布：负责全部绘制、鼠标交互、拖拽排序与拖放接收
@MainActor
final class BoxContentView: NSView, NSDraggingSource {

    // MARK: - 依赖

    let store: AppStore
    let boxID: UUID
    weak var delegate: BoxContentViewDelegate?

    var box: BoxModel
    var settings: AppSettings
    var isCollapsed: Bool = false

    var onMouseEntered: (() -> Void)?
    var onMouseExited: (() -> Void)?

    // MARK: - 交互状态

    private var trackingArea: NSTrackingArea?
    private var scrollOffset: CGFloat = 0
    private var selectedPath: String?
    private var hoveredIndex: Int?
    private var dropIndex: Int?
    private var isDropTarget = false
    private var draggingPaths: [String]?

    private var mouseDownInfo: (point: CGPoint, index: Int?)?
    private var isDraggingWindow = false
    private var dragStartScreen: CGPoint = .zero
    private var dragInitialOrigin: CGPoint = .zero
    private var isResizingWindow = false
    private var resizeInitialFrame: CGRect = .zero
    private var resizeInitialMouse: CGPoint = .zero

    // MARK: - 初始化

    init(store: AppStore, box: BoxModel, settings: AppSettings) {
        self.store = store
        self.boxID = box.id
        self.box = box
        self.settings = settings
        super.init(frame: .zero)
        wantsLayer = true
        registerForDraggedTypes([.fileURL, .auraDeskItem])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: - 外部同步

    func apply(box newBox: BoxModel, settings newSettings: AppSettings) {
        box = newBox
        settings = newSettings
        let m = metrics()
        if scrollOffset > m.maxScroll { scrollOffset = m.maxScroll }
        if let selected = selectedPath, !newBox.items.contains(where: { $0.path == selected }) {
            selectedPath = nil
        }
        if let hovered = hoveredIndex, hovered >= newBox.items.count {
            hoveredIndex = nil
        }
        if let di = dropIndex, di > newBox.items.count {
            dropIndex = newBox.items.count
        }
        needsDisplay = true
    }

    func metrics() -> BoxLayoutMetrics {
        BoxLayoutEngine.compute(
            size: bounds.size,
            itemCount: box.items.count,
            settings: settings,
            collapsed: isCollapsed,
            titlePosition: box.titlePosition,
            scrollOffset: scrollOffset
        )
    }

    // MARK: - 追踪区域与悬停

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea { removeTrackingArea(existing) }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        onMouseEntered?()
    }

    override func mouseExited(with event: NSEvent) {
        hoveredIndex = nil
        needsDisplay = true
        onMouseExited?()
    }

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let idx = itemIndex(at: p)
        if idx != hoveredIndex {
            hoveredIndex = idx
            needsDisplay = true
        }
    }

    // MARK: - 辅助

    private var isDarkAppearance: Bool {
        effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    /// 设置里的「背景透明度」：0% = 完全不透明，100% = 完全透明
    private var opacityFraction: CGFloat {
        let transparency = CGFloat(min(max(settings.boxBackgroundOpacity, 0), 100)) / 100
        return 1 - transparency
    }

    private func effectiveCornerRadius(for height: CGFloat) -> CGFloat {
        let r = CGFloat(settings.boxCornerRadius)
        return max(0, min(r, min(bounds.width, height) / 2))
    }

    private func itemIndex(at p: CGPoint) -> Int? {
        let m = metrics()
        guard !isCollapsed, m.contentRect.contains(p) else { return nil }
        return m.items.first(where: { $0.cell.contains(p) })?.index
    }

    private func displayName(for path: String) -> String {
        let name = (path as NSString).lastPathComponent
        switch settings.nameDisplayMode {
        case .full:
            return name
        case .hideExtension:
            var isDirectory: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            if exists && isDirectory.boolValue && !path.lowercased().hasSuffix(".app") {
                return name
            }
            let stripped = (name as NSString).deletingPathExtension
            return stripped.isEmpty ? name : stripped
        }
    }

    // MARK: - 绘制

    override func draw(_ dirtyRect: NSRect) {
        let m = metrics()
        let radius = effectiveCornerRadius(for: bounds.height)
        let opacity = opacityFraction
        let dark = isDarkAppearance

        (superview as? BoxRootView)?.updateBlur(isDark: dark, radius: radius, opacity: opacity)

        let clipPath = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)

        // 1. 背景着色 + 2. 内容（裁剪在圆角内）
        NSGraphicsContext.saveGraphicsState()
        clipPath.addClip()
        let tint = dark
            ? NSColor(calibratedWhite: 0.09, alpha: 0.55 * opacity)
            : NSColor(calibratedWhite: 1.0, alpha: 0.55 * opacity)
        tint.setFill()
        clipPath.fill()
        drawContent(in: m, dark: dark)
        NSGraphicsContext.restoreGraphicsState()

        // 3. 细边框（保持固定可见度，不随背景透明度一起消失）
        let borderPath = NSBezierPath(
            roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5),
            xRadius: max(0, radius - 0.5),
            yRadius: max(0, radius - 0.5)
        )
        borderPath.lineWidth = 1
        let borderColor: NSColor = dark
            ? NSColor(calibratedWhite: 1.0, alpha: 0.16)
            : NSColor(calibratedWhite: 0.0, alpha: 0.10)
        borderColor.setStroke()
        borderPath.stroke()

        // 4. 拖放高亮外框
        if isDropTarget && !isCollapsed {
            let outline = NSBezierPath(
                roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5),
                xRadius: max(0, radius - 1.5),
                yRadius: max(0, radius - 1.5)
            )
            outline.lineWidth = 2.5
            NSColor.controlAccentColor.setStroke()
            outline.stroke()
        }
    }

    private func drawContent(in m: BoxLayoutMetrics, dark: Bool) {
        if isCollapsed {
            drawHeader(m, dark: dark)
            return
        }

        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: m.contentRect).addClip()
        if box.items.isEmpty {
            drawEmptyState(m)
        } else {
            drawItems(m, dark: dark)
            drawInsertionLine(m)
        }
        NSGraphicsContext.restoreGraphicsState()

        drawScrollIndicator(m, dark: dark)
        drawHeader(m, dark: dark)
        if !box.locked {
            drawResizeHandle(dark: dark)
        }
    }

    private func drawItems(_ m: BoxLayoutMetrics, dark: Bool) {
        for frame in m.items {
            guard frame.index < box.items.count else { continue }
            let item = box.items[frame.index]
            let isSelected = selectedPath == item.path
            let isHovered = hoveredIndex == frame.index

            if isSelected || isHovered {
                let bgRect = frame.cell.insetBy(dx: -3, dy: -2)
                let path = NSBezierPath(roundedRect: bgRect, xRadius: 7, yRadius: 7)
                if isSelected {
                    NSColor.controlAccentColor.withAlphaComponent(dark ? 0.30 : 0.20).setFill()
                } else {
                    NSColor.labelColor.withAlphaComponent(dark ? 0.09 : 0.06).setFill()
                }
                path.fill()
            }

            let icon = IconProvider.shared.icon(
                forPath: item.path,
                pointSize: CGFloat(settings.boxIconSize)
            )
            icon.draw(
                in: frame.icon,
                from: .zero,
                operation: .sourceOver,
                fraction: 1,
                respectFlipped: true,
                hints: nil
            )

            if settings.showItemLabels && frame.label.height > 0 {
                let style = NSMutableParagraphStyle()
                style.alignment = .center
                style.lineBreakMode = .byTruncatingMiddle
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: CGFloat(settings.boxLabelTextSize), weight: .regular),
                    .foregroundColor: NSColor.labelColor,
                    .paragraphStyle: style
                ]
                let text = NSAttributedString(string: displayName(for: item.path), attributes: attrs)
                let rect = frame.label.insetBy(dx: 0, dy: -2)
                text.draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            }
        }
    }

    private func drawEmptyState(_ m: BoxLayoutMetrics) {
        let area = m.contentRect
        guard area.height > 20 else { return }
        let style = NSMutableParagraphStyle()
        style.alignment = .center

        let title = NSAttributedString(string: "这个收纳盒是空的", attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .medium),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: style
        ])
        let subtitle = NSAttributedString(
            string: isDropTarget ? "松开以放入" : "把桌面文件拖进来收纳",
            attributes: [
                .font: NSFont.systemFont(ofSize: 11),
                .foregroundColor: isDropTarget ? NSColor.controlAccentColor : NSColor.tertiaryLabelColor,
                .paragraphStyle: style
            ]
        )
        let centerY = area.midY
        title.draw(in: NSRect(x: area.minX + 8, y: centerY - 22, width: area.width - 16, height: 18))
        subtitle.draw(in: NSRect(x: area.minX + 8, y: centerY + 1, width: area.width - 16, height: 16))
    }

    private func drawHeader(_ m: BoxLayoutMetrics, dark: Bool) {
        if !isCollapsed {
            let sepY = box.titlePosition == .top ? m.headerRect.maxY - 0.5 : m.headerRect.minY
            let sep = NSBezierPath()
            sep.move(to: CGPoint(x: BoxLayoutConstants.padding, y: sepY))
            sep.line(to: CGPoint(x: bounds.width - BoxLayoutConstants.padding, y: sepY))
            sep.lineWidth = 1
            (dark ? NSColor(calibratedWhite: 1, alpha: 0.07) : NSColor(calibratedWhite: 0, alpha: 0.06)).setStroke()
            sep.stroke()
        }

        let titleRect = NSRect(
            x: BoxLayoutConstants.padding + 2,
            y: m.headerRect.midY - 9,
            width: max(0, m.menuButtonRect.minX - 8 - (BoxLayoutConstants.padding + 2)),
            height: 18
        )
        let style = NSMutableParagraphStyle()
        style.alignment = .left
        style.lineBreakMode = .byTruncatingTail
        let displayTitle = box.title.isEmpty ? "未命名收纳盒" : box.title
        let title = NSAttributedString(string: displayTitle, attributes: [
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
            .foregroundColor: box.title.isEmpty ? NSColor.secondaryLabelColor : NSColor.labelColor,
            .paragraphStyle: style
        ])
        title.draw(with: titleRect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])

        if box.locked {
            let config = NSImage.SymbolConfiguration(pointSize: 10, weight: .semibold)
                .applying(NSImage.SymbolConfiguration(paletteColors: [NSColor.secondaryLabelColor]))
            if let lock = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: "已锁定")?
                .withSymbolConfiguration(config) {
                let iconRect = NSRect(x: m.menuButtonRect.minX - 18, y: m.headerRect.midY - 6, width: 12, height: 12)
                lock.draw(in: iconRect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
            }
        }

        // 三个圆点组成的“更多”按钮
        let center = CGPoint(x: m.menuButtonRect.midX, y: m.menuButtonRect.midY)
        NSColor.secondaryLabelColor.setFill()
        for offset in [-5.5, 0, 5.5] as [CGFloat] {
            let dotRect = CGRect(x: center.x + offset - 1.6, y: center.y - 1.6, width: 3.2, height: 3.2)
            NSBezierPath(ovalIn: dotRect).fill()
        }
    }

    private func drawResizeHandle(dark: Bool) {
        let inset: CGFloat = 4
        let w = bounds.width
        let h = bounds.height
        let path = NSBezierPath()
        path.move(to: CGPoint(x: w - inset, y: h - inset - 8))
        path.line(to: CGPoint(x: w - inset - 8, y: h - inset))
        path.move(to: CGPoint(x: w - inset, y: h - inset - 4))
        path.line(to: CGPoint(x: w - inset - 4, y: h - inset))
        path.move(to: CGPoint(x: w - inset, y: h - inset - 12))
        path.line(to: CGPoint(x: w - inset - 12, y: h - inset))
        path.lineWidth = 1.5
        path.lineCapStyle = .round
        (dark ? NSColor(calibratedWhite: 1, alpha: 0.28) : NSColor(calibratedWhite: 0, alpha: 0.22)).setStroke()
        path.stroke()
    }

    private func drawScrollIndicator(_ m: BoxLayoutMetrics, dark: Bool) {
        guard m.maxScroll > 0.5, m.contentRect.height > 10 else { return }
        let track = CGRect(x: bounds.width - 6, y: m.contentRect.minY + 2, width: 3, height: m.contentRect.height - 4)
        (dark ? NSColor(calibratedWhite: 1, alpha: 0.08) : NSColor(calibratedWhite: 0, alpha: 0.05)).setFill()
        NSBezierPath(roundedRect: track, xRadius: 1.5, yRadius: 1.5).fill()

        let visibleFraction = min(1, m.contentRect.height / max(1, m.gridHeight))
        let thumbHeight = max(22, track.height * visibleFraction)
        let progress = m.maxScroll > 0 ? min(max(scrollOffset, 0), m.maxScroll) / m.maxScroll : 0
        let thumbY = track.minY + (track.height - thumbHeight) * progress
        let thumb = CGRect(x: track.minX, y: thumbY, width: track.width, height: thumbHeight)
        (dark ? NSColor(calibratedWhite: 1, alpha: 0.28) : NSColor(calibratedWhite: 0, alpha: 0.22)).setFill()
        NSBezierPath(roundedRect: thumb, xRadius: 1.5, yRadius: 1.5).fill()
    }

    private func drawInsertionLine(_ m: BoxLayoutMetrics) {
        guard isDropTarget, let idx = dropIndex, !m.items.isEmpty else { return }
        let gapX = CGFloat(settings.boxIconGapX)
        var rect: CGRect?
        if idx < m.items.count {
            let f = m.items[idx]
            rect = CGRect(x: f.cell.minX - gapX / 2 - 1.5, y: f.cell.minY + 2, width: 3, height: f.cell.height - 4)
        } else if let last = m.items.last {
            rect = CGRect(x: last.cell.maxX + gapX / 2 - 1.5, y: last.cell.minY + 2, width: 3, height: last.cell.height - 4)
        }
        guard let lineRect = rect else { return }
        NSColor.controlAccentColor.setFill()
        NSBezierPath(roundedRect: lineRect, xRadius: 1.5, yRadius: 1.5).fill()
    }

    // MARK: - 鼠标交互

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let m = metrics()

        if isCollapsed {
            if m.menuButtonRect.contains(p) {
                showBoxMenu(anchor: m.menuButtonRect)
                return
            }
            if event.clickCount >= 2 {
                delegate?.boxContentViewRequestRename(self)
                return
            }
            beginWindowDrag()
            return
        }

        if m.menuButtonRect.contains(p) {
            showBoxMenu(anchor: m.menuButtonRect)
            return
        }
        if !box.locked && m.resizeHandleRect.contains(p) {
            beginResize()
            return
        }
        if m.headerRect.contains(p) {
            if event.clickCount >= 2 {
                delegate?.boxContentViewRequestRename(self)
                return
            }
            beginWindowDrag()
            return
        }
        if let idx = itemIndex(at: p), idx < box.items.count {
            selectedPath = box.items[idx].path
            needsDisplay = true
            if event.clickCount >= 2 {
                if settings.doubleClickOpenItems {
                    openItem(path: box.items[idx].path)
                }
                mouseDownInfo = nil
                return
            }
            mouseDownInfo = (p, idx)
            return
        }
        selectedPath = nil
        mouseDownInfo = (p, nil)
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        if isResizingWindow {
            updateResize()
            return
        }
        if isDraggingWindow {
            updateWindowDrag()
            return
        }
        guard let info = mouseDownInfo, let idx = info.index else { return }
        let p = convert(event.locationInWindow, from: nil)
        if hypot(p.x - info.point.x, p.y - info.point.y) > 4 {
            mouseDownInfo = nil
            startItemDrag(index: idx, event: event)
        }
    }

    override func mouseUp(with event: NSEvent) {
        if isResizingWindow {
            finishResize()
            return
        }
        if isDraggingWindow {
            finishWindowDrag()
            return
        }
        if let info = mouseDownInfo, let idx = info.index, idx < box.items.count,
           !settings.doubleClickOpenItems {
            _ = info
            openItem(path: box.items[idx].path)
        }
        mouseDownInfo = nil
    }

    override func scrollWheel(with event: NSEvent) {
        guard !isCollapsed else { return }
        let m = metrics()
        guard m.maxScroll > 0 else { return }
        let delta: CGFloat = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 12
        scrollOffset = min(max(scrollOffset - delta, 0), m.maxScroll)
        needsDisplay = true
    }

    // MARK: - 窗口拖动

    private func beginWindowDrag() {
        guard !box.locked else { return }
        isDraggingWindow = true
        dragStartScreen = NSEvent.mouseLocation
        dragInitialOrigin = window?.frame.origin ?? .zero
        delegate?.boxContentViewDidBeginFrameEdit(self)
    }

    private func updateWindowDrag() {
        guard let win = window else { return }
        let current = NSEvent.mouseLocation
        var origin = CGPoint(
            x: dragInitialOrigin.x + (current.x - dragStartScreen.x),
            y: dragInitialOrigin.y + (current.y - dragStartScreen.y)
        )
        if settings.snapToEdges {
            let others = delegate?.boxContentView(self, otherFramesExcluding: boxID) ?? []
            let screens = NSScreen.screens.map { $0.visibleFrame }
            origin = SnapEngine.snapOrigin(
                proposed: origin,
                size: win.frame.size,
                others: others,
                screens: screens,
                threshold: CGFloat(settings.snapThreshold)
            )
        }
        win.setFrameOrigin(origin)
    }

    private func finishWindowDrag() {
        isDraggingWindow = false
        delegate?.boxContentViewDidFinishFrameEdit(self)
    }

    // MARK: - 窗口缩放（右下角）

    private func beginResize() {
        guard let win = window, !box.locked else { return }
        isResizingWindow = true
        resizeInitialFrame = win.frame
        resizeInitialMouse = NSEvent.mouseLocation
        delegate?.boxContentViewDidBeginFrameEdit(self)
    }

    private func updateResize() {
        guard let win = window else { return }
        let current = NSEvent.mouseLocation
        let dx = current.x - resizeInitialMouse.x
        let dy = current.y - resizeInitialMouse.y
        let initial = resizeInitialFrame
        let top = initial.maxY
        let left = initial.minX
        let minSize = BoxLayoutEngine.minBoxSize(settings: settings)
        var width = max(minSize.width, initial.width + dx)
        var height = max(minSize.height, initial.height - dy)
        let threshold = CGFloat(settings.snapThreshold)
        let others = delegate?.boxContentView(self, otherFramesExcluding: boxID) ?? []

        // 宽/高接近其他收纳盒时直接吸附到相同尺寸，方便把多个盒子调成统一大小
        let sizeThreshold = min(threshold, 8)
        let matchedWidth: CGFloat? = settings.snapToEdges
            ? BoxLayoutEngine.matchedDimension(proposed: width, candidates: others.map { $0.width }, threshold: sizeThreshold)
            : nil
        let matchedHeight: CGFloat? = settings.snapToEdges
            ? BoxLayoutEngine.matchedDimension(proposed: height, candidates: others.map { $0.height }, threshold: sizeThreshold)
            : nil

        if settings.boxResizeGridEnabled {
            let snapped = BoxLayoutEngine.gridSnappedSize(
                proposed: CGSize(width: width, height: height),
                settings: settings
            )
            width = matchedWidth ?? snapped.width
            height = matchedHeight ?? snapped.height
        } else if settings.snapToEdges {
            let screens = NSScreen.screens.map { $0.visibleFrame }
            var xCandidates: [CGFloat] = []
            var yCandidates: [CGFloat] = []
            for r in others + screens {
                xCandidates.append(r.minX)
                xCandidates.append(r.maxX)
                yCandidates.append(r.minY)
                yCandidates.append(r.maxY)
            }
            let right = SnapEngine.snapAxisValue(left + width, candidates: xCandidates, threshold: threshold)
            let bottom = SnapEngine.snapAxisValue(top - height, candidates: yCandidates, threshold: threshold)
            width = matchedWidth ?? max(minSize.width, right - left)
            height = matchedHeight ?? max(minSize.height, top - bottom)
        }

        let newFrame = CGRect(x: left, y: top - height, width: width, height: height)
        if newFrame != win.frame {
            win.setFrame(newFrame, display: true)
        }
    }

    private func finishResize() {
        isResizingWindow = false
        delegate?.boxContentViewDidFinishFrameEdit(self)
    }

    // MARK: - 打开与移除项目

    private func openItem(path: String) {
        if FileManager.default.fileExists(atPath: path) {
            NSWorkspace.shared.open(URL(fileURLWithPath: path))
        } else {
            NSSound.beep()
            delegate?.boxContentViewRequestRefresh(self)
        }
    }

    private func trashItem(path: String) {
        let url = URL(fileURLWithPath: path)
        do {
            var resulting: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &resulting)
            store.removeItemsEverywhere([path])
        } catch {
            showSimpleAlert(title: "无法移到废纸篓", message: error.localizedDescription)
        }
    }

    private func showSimpleAlert(title: String, message: String) {
        AppActivation.activate()
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    // MARK: - 项目拖拽（源）

    private func startItemDrag(index: Int, event: NSEvent) {
        guard index < box.items.count else { return }
        let item = box.items[index]
        let pbItem = NSPasteboardItem()
        let payload = DragPayload(boxID: boxID, paths: [item.path])
        if let data = try? JSONEncoder().encode(payload) {
            pbItem.setData(data, forType: .auraDeskItem)
        }
        let draggingItem = NSDraggingItem(pasteboardWriter: pbItem)
        let m = metrics()
        let frame = m.items.first(where: { $0.index == index })?.icon
            ?? CGRect(x: 10, y: 42, width: settings.boxIconSize, height: settings.boxIconSize)
        let icon = IconProvider.shared.icon(forPath: item.path, pointSize: CGFloat(settings.boxIconSize))
        let preview = (icon.copy() as? NSImage) ?? icon
        preview.size = NSSize(width: settings.boxIconSize * 0.9, height: settings.boxIconSize * 0.9)
        draggingItem.setDraggingFrame(frame, contents: preview)
        draggingPaths = [item.path]
        let session = beginDraggingSession(with: [draggingItem], event: event, source: self)
        session.animatesToStartingPositionsOnCancelOrFail = true
        session.draggingFormation = .none
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .withinApplication ? .move : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        let paths = draggingPaths
        draggingPaths = nil
        guard operation.isEmpty, let paths = paths else { return }
        // 拖到收纳盒之外：只是取消分组，文件留在原位
        if let win = window, win.frame.contains(screenPoint) { return }
        store.removeItems(paths, from: boxID)
    }

    // MARK: - 项目拖拽（目标）

    private func internalPayload(from sender: NSDraggingInfo) -> DragPayload? {
        guard let data = sender.draggingPasteboard.data(forType: .auraDeskItem) else { return nil }
        return try? JSONDecoder().decode(DragPayload.self, from: data)
    }

    private func externalFileURLs(from sender: NSDraggingInfo) -> [URL]? {
        let pb = sender.draggingPasteboard
        guard let objects = pb.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [NSURL] else { return nil }
        let urls = objects.map { $0 as URL }.filter { $0.isFileURL }
        return urls.isEmpty ? nil : urls
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !isCollapsed else { return [] }
        if internalPayload(from: sender) != nil {
            isDropTarget = true
            updateDropIndex(sender)
            needsDisplay = true
            return .move
        }
        if externalFileURLs(from: sender) != nil {
            isDropTarget = true
            updateDropIndex(sender)
            needsDisplay = true
            return .copy
        }
        return []
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard isDropTarget, !isCollapsed else { return [] }
        autoScrollIfNeeded(sender)
        updateDropIndex(sender)
        return internalPayload(from: sender) != nil ? .move : .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        isDropTarget = false
        dropIndex = nil
        needsDisplay = true
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !isCollapsed
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard !isCollapsed else { return false }
        let p = convert(sender.draggingLocation, from: nil)
        let m = metrics()
        let idx = dropIndex ?? BoxLayoutEngine.insertionIndex(
            for: p,
            metrics: m,
            gapX: CGFloat(settings.boxIconGapX),
            gapY: CGFloat(settings.boxIconGapY)
        )
        isDropTarget = false
        dropIndex = nil
        needsDisplay = true

        if let payload = internalPayload(from: sender) {
            store.moveItems(from: payload.boxID, paths: payload.paths, to: boxID, at: idx)
            return true
        }
        if let urls = externalFileURLs(from: sender) {
            store.addItems(urls.map { $0.standardizedFileURL.path }, to: boxID, at: idx)
            return true
        }
        return false
    }

    private func updateDropIndex(_ sender: NSDraggingInfo) {
        let p = convert(sender.draggingLocation, from: nil)
        let m = metrics()
        let idx = BoxLayoutEngine.insertionIndex(
            for: p,
            metrics: m,
            gapX: CGFloat(settings.boxIconGapX),
            gapY: CGFloat(settings.boxIconGapY)
        )
        if dropIndex != idx {
            dropIndex = idx
            needsDisplay = true
        }
    }

    private func autoScrollIfNeeded(_ sender: NSDraggingInfo) {
        let p = convert(sender.draggingLocation, from: nil)
        let m = metrics()
        guard m.maxScroll > 0 else { return }
        let edge: CGFloat = 26
        if p.y < m.contentRect.minY + edge && scrollOffset > 0 {
            scrollOffset = max(0, scrollOffset - 12)
            needsDisplay = true
        } else if p.y > m.contentRect.maxY - edge && scrollOffset < m.maxScroll {
            scrollOffset = min(m.maxScroll, scrollOffset + 12)
            needsDisplay = true
        }
    }

    // MARK: - 右键菜单

    override func menu(for event: NSEvent) -> NSMenu? {
        let p = convert(event.locationInWindow, from: nil)
        if !isCollapsed, let idx = itemIndex(at: p), idx < box.items.count {
            return makeItemMenu(path: box.items[idx].path)
        }
        return makeBoxMenu()
    }

    private func menuItem(_ title: String, action: Selector, represented: Any? = nil) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.representedObject = represented
        item.isEnabled = true
        return item
    }

    private func makeItemMenu(path: String) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(menuItem("打开", action: #selector(ctxOpenItem(_:)), represented: path))
        menu.addItem(menuItem("在访达中显示", action: #selector(ctxRevealItem(_:)), represented: path))
        menu.addItem(.separator())
        menu.addItem(menuItem("重命名…", action: #selector(ctxRenameItem(_:)), represented: path))
        menu.addItem(menuItem("移到废纸篓", action: #selector(ctxTrashItem(_:)), represented: path))
        menu.addItem(.separator())
        menu.addItem(menuItem("从收纳盒中移除", action: #selector(ctxRemoveItem(_:)), represented: path))
        return menu
    }

    private func makeBoxMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(menuItem("新建收纳盒", action: #selector(ctxNewBox(_:))))
        menu.addItem(menuItem("自动整理桌面…", action: #selector(ctxAutoOrganize(_:))))
        menu.addItem(menuItem("刷新", action: #selector(ctxRefresh(_:))))
        menu.addItem(.separator())
        menu.addItem(menuItem("重命名…", action: #selector(ctxRenameBox(_:))))

        let titleItem = NSMenuItem(title: "标题位置", action: nil, keyEquivalent: "")
        let titleSub = NSMenu()
        titleSub.autoenablesItems = false
        let topItem = menuItem("上方", action: #selector(ctxTitleTop(_:)))
        topItem.state = box.titlePosition == .top ? .on : .off
        let bottomItem = menuItem("下方", action: #selector(ctxTitleBottom(_:)))
        bottomItem.state = box.titlePosition == .bottom ? .on : .off
        titleSub.addItem(topItem)
        titleSub.addItem(bottomItem)
        titleItem.submenu = titleSub
        menu.addItem(titleItem)

        let autoItem = menuItem("自动收起", action: #selector(ctxToggleAutoCollapse(_:)))
        autoItem.state = box.autoCollapse ? .on : .off
        menu.addItem(autoItem)

        let lockItem = menuItem("锁定布局", action: #selector(ctxToggleLocked(_:)))
        lockItem.state = box.locked ? .on : .off
        menu.addItem(lockItem)

        let idleItem = NSMenuItem(title: "闲置可见度", action: nil, keyEquivalent: "")
        let idleSub = NSMenu()
        idleSub.autoenablesItems = false
        let levels: [(String, Double)] = [
            ("100%", 1.0), ("80%", 0.8), ("60%", 0.6),
            ("40%", 0.4), ("20%", 0.2), ("完全透明", 0.0)
        ]
        for (label, value) in levels {
            let mi = menuItem(label, action: #selector(ctxSetIdleVisibility(_:)), represented: NSNumber(value: value))
            mi.state = abs(box.cappedIdleVisibility - value) < 0.001 ? .on : .off
            idleSub.addItem(mi)
        }
        idleItem.submenu = idleSub
        menu.addItem(idleItem)

        menu.addItem(.separator())
        menu.addItem(menuItem("统一尺寸为 300×300", action: #selector(ctxUnifyStandardSize(_:))))
        menu.addItem(menuItem("以本盒尺寸统一其他盒", action: #selector(ctxUnifySizeFromSelf(_:))))
        let arrangeItem = menuItem("对齐排列所有收纳盒", action: #selector(ctxArrangeAll(_:)))
        arrangeItem.isEnabled = store.state.boxes.count > 1
        menu.addItem(arrangeItem)

        menu.addItem(.separator())
        menu.addItem(menuItem("打开设置…", action: #selector(ctxOpenSettings(_:))))
        menu.addItem(.separator())
        let deleteItem = menuItem("删除收纳盒…", action: #selector(ctxDeleteBox(_:)))
        deleteItem.attributedTitle = NSAttributedString(
            string: "删除收纳盒…",
            attributes: [.foregroundColor: NSColor.systemRed]
        )
        menu.addItem(deleteItem)
        return menu
    }

    private func showBoxMenu(anchor: CGRect) {
        AppActivation.activate()
        let menu = makeBoxMenu()
        let location = NSPoint(x: anchor.minX, y: anchor.maxY + 2)
        menu.popUp(positioning: nil, at: location, in: self)
    }

    // MARK: - 菜单动作

    @objc private func ctxOpenItem(_ sender: NSMenuItem) {
        if let path = sender.representedObject as? String { openItem(path: path) }
    }

    @objc private func ctxRevealItem(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    @objc private func ctxRenameItem(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        delegate?.boxContentViewRequestRenameItem(self, path: path)
    }

    @objc private func ctxTrashItem(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        trashItem(path: path)
    }

    @objc private func ctxRemoveItem(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        store.removeItems([path], from: boxID)
    }

    @objc private func ctxNewBox(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestNewBox(self)
    }

    @objc private func ctxAutoOrganize(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestAutoOrganize(self)
    }

    @objc private func ctxRefresh(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestRefresh(self)
    }

    @objc private func ctxRenameBox(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestRename(self)
    }

    @objc private func ctxTitleTop(_ sender: NSMenuItem) {
        store.updateBox(boxID) { $0.titlePosition = .top }
    }

    @objc private func ctxTitleBottom(_ sender: NSMenuItem) {
        store.updateBox(boxID) { $0.titlePosition = .bottom }
    }

    @objc private func ctxToggleAutoCollapse(_ sender: NSMenuItem) {
        store.updateBox(boxID) { $0.autoCollapse.toggle() }
    }

    @objc private func ctxToggleLocked(_ sender: NSMenuItem) {
        store.updateBox(boxID) { $0.locked.toggle() }
    }

    @objc private func ctxSetIdleVisibility(_ sender: NSMenuItem) {
        guard let number = sender.representedObject as? NSNumber else { return }
        store.updateBox(boxID) { $0.idleVisibility = number.doubleValue }
    }

    @objc private func ctxUnifyStandardSize(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestUnifyStandardSize(self)
    }

    @objc private func ctxUnifySizeFromSelf(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestUnifySizeFromSelf(self)
    }

    @objc private func ctxArrangeAll(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestArrangeAll(self)
    }

    @objc private func ctxOpenSettings(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestOpenSettings(self)
    }

    @objc private func ctxDeleteBox(_ sender: NSMenuItem) {
        delegate?.boxContentViewRequestDeleteBox(self)
    }
}