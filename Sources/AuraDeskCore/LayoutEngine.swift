import Foundation
import CoreGraphics

public enum BoxLayoutConstants {
    public static let headerHeight: CGFloat = 36
    public static let padding: CGFloat = 10
    /// 标题栏与内容区域之间的间距
    public static let headerContentGap: CGFloat = 6
    public static let menuButtonSize: CGFloat = 24
    public static let resizeHandleSize: CGFloat = 18
    public static let defaultBoxWidth: CGFloat = 300
    public static let defaultBoxHeight: CGFloat = 300
    public static let minimumColumns: Int = 2
    public static let minimumRows: Int = 1
}

public struct BoxItemFrame: Equatable, Sendable {
    public let index: Int
    public let cell: CGRect
    public let icon: CGRect
    public let label: CGRect
}

public struct BoxLayoutMetrics: Equatable, Sendable {
    public let size: CGSize
    public let headerRect: CGRect
    public let contentRect: CGRect
    public let cellWidth: CGFloat
    public let cellHeight: CGFloat
    public let columns: Int
    public let rows: Int
    public let gridHeight: CGFloat
    public let maxScroll: CGFloat
    public let items: [BoxItemFrame]
    public let menuButtonRect: CGRect
    public let resizeHandleRect: CGRect
    public let collapsed: Bool
    public let emptyStateRect: CGRect
}

/// 收纳盒内部布局的纯计算逻辑（flipped 坐标：原点在左上角）
public enum BoxLayoutEngine {

    public static func labelHeight(for settings: AppSettings) -> CGFloat {
        guard settings.showItemLabels else { return 0 }
        return ceil(settings.boxLabelTextSize * 1.4)
    }

    public static func cellHeight(for settings: AppSettings) -> CGFloat {
        let label = labelHeight(for: settings)
        return settings.boxIconSize + (label > 0 ? 4 + label : 0)
    }

    public static func compute(
        size: CGSize,
        itemCount: Int,
        settings: AppSettings,
        collapsed: Bool,
        titlePosition: TitlePosition,
        scrollOffset: CGFloat = 0
    ) -> BoxLayoutMetrics {
        let width = max(size.width, 1)
        let height = max(size.height, 1)
        let pad = BoxLayoutConstants.padding
        let headerHeight = BoxLayoutConstants.headerHeight
        let cellWidth = max(24, settings.boxFilenameWidth)
        let cellHeight = self.cellHeight(for: settings)
        let gapX = settings.boxIconGapX
        let gapY = settings.boxIconGapY

        if collapsed {
            let headerRect = CGRect(x: 0, y: 0, width: width, height: height)
            let collapsedMenu = CGRect(
                x: width - pad - BoxLayoutConstants.menuButtonSize,
                y: (height - BoxLayoutConstants.menuButtonSize) / 2,
                width: BoxLayoutConstants.menuButtonSize,
                height: BoxLayoutConstants.menuButtonSize
            )
            return BoxLayoutMetrics(
                size: size,
                headerRect: headerRect,
                contentRect: .zero,
                cellWidth: cellWidth,
                cellHeight: 0,
                columns: 1,
                rows: 0,
                gridHeight: 0,
                maxScroll: 0,
                items: [],
                menuButtonRect: collapsedMenu,
                resizeHandleRect: .zero,
                collapsed: true,
                emptyStateRect: .zero
            )
        }

        let headerY: CGFloat = titlePosition == .top ? 0 : height - headerHeight
        let headerRect = CGRect(x: 0, y: headerY, width: width, height: headerHeight)

        let contentTop: CGFloat = titlePosition == .top ? headerHeight + BoxLayoutConstants.headerContentGap : pad
        let contentBottomInset: CGFloat = titlePosition == .bottom ? headerHeight + BoxLayoutConstants.headerContentGap : pad
        let contentRect = CGRect(
            x: pad,
            y: contentTop,
            width: max(0, width - pad * 2),
            height: max(0, height - contentTop - contentBottomInset)
        )

        let columns = max(1, Int(floor((contentRect.width + gapX) / (cellWidth + gapX))))
        let gridWidth = CGFloat(columns) * cellWidth + CGFloat(columns - 1) * gapX
        let startX = contentRect.minX + max(0, (contentRect.width - gridWidth) / 2)
        let rows = itemCount == 0 ? 0 : Int(ceil(Double(itemCount) / Double(columns)))
        let gridHeight = rows == 0 ? 0 : CGFloat(rows) * cellHeight + CGFloat(rows - 1) * gapY
        let maxScroll = max(0, gridHeight - contentRect.height)
        let offset = min(max(0, scrollOffset), maxScroll)

        var frames: [BoxItemFrame] = []
        frames.reserveCapacity(itemCount)
        let iconSize = settings.boxIconSize
        let labelH = labelHeight(for: settings)
        for index in 0..<itemCount {
            let row = index / columns
            let col = index % columns
            let cellX = startX + CGFloat(col) * (cellWidth + gapX)
            let cellY = contentRect.minY + CGFloat(row) * (cellHeight + gapY) - offset
            let cell = CGRect(x: cellX, y: cellY, width: cellWidth, height: cellHeight)
            let icon = CGRect(
                x: cell.minX + (cellWidth - iconSize) / 2,
                y: cell.minY,
                width: iconSize,
                height: iconSize
            )
            var label = CGRect.zero
            if settings.showItemLabels && labelH > 0 {
                label = CGRect(x: cell.minX, y: icon.maxY + 4, width: cellWidth, height: labelH)
            }
            frames.append(BoxItemFrame(index: index, cell: cell, icon: icon, label: label))
        }

        let menuRect = CGRect(
            x: width - pad - BoxLayoutConstants.menuButtonSize,
            y: headerY + (headerHeight - BoxLayoutConstants.menuButtonSize) / 2,
            width: BoxLayoutConstants.menuButtonSize,
            height: BoxLayoutConstants.menuButtonSize
        )
        let resizeRect = CGRect(
            x: width - BoxLayoutConstants.resizeHandleSize,
            y: height - BoxLayoutConstants.resizeHandleSize,
            width: BoxLayoutConstants.resizeHandleSize,
            height: BoxLayoutConstants.resizeHandleSize
        )

        return BoxLayoutMetrics(
            size: size,
            headerRect: headerRect,
            contentRect: contentRect,
            cellWidth: cellWidth,
            cellHeight: cellHeight,
            columns: columns,
            rows: rows,
            gridHeight: gridHeight,
            maxScroll: maxScroll,
            items: frames,
            menuButtonRect: menuRect,
            resizeHandleRect: resizeRect,
            collapsed: false,
            emptyStateRect: contentRect
        )
    }

    /// 按完整图标行列吸附尺寸（用于“按网格调整大小”）
    public static func gridSnappedSize(proposed: CGSize, settings: AppSettings) -> CGSize {
        let pad = BoxLayoutConstants.padding
        let headerHeight = BoxLayoutConstants.headerHeight
        let gapX = settings.boxIconGapX
        let gapY = settings.boxIconGapY
        let cellW = max(24, settings.boxFilenameWidth)
        let cellH = cellHeight(for: settings)

        let rawCols = (proposed.width - pad * 2 + gapX) / (cellW + gapX)
        let cols = max(BoxLayoutConstants.minimumColumns, Int(rawCols.rounded()))
        let width = pad * 2 + CGFloat(cols) * cellW + CGFloat(cols - 1) * gapX

        let gridAvail = proposed.height - headerHeight - BoxLayoutConstants.headerContentGap - pad
        let rawRows = (gridAvail + gapY) / (cellH + gapY)
        let rows = max(BoxLayoutConstants.minimumRows, Int(rawRows.rounded()))
        let height = headerHeight + BoxLayoutConstants.headerContentGap + pad
            + CGFloat(rows) * cellH + CGFloat(rows - 1) * gapY

        return CGSize(width: max(width, minBoxSize(settings: settings).width),
                      height: max(height, minBoxSize(settings: settings).height))
    }

    /// 最小尺寸：2 列图标 × 1 行图标
    public static func minBoxSize(settings: AppSettings) -> CGSize {
        let pad = BoxLayoutConstants.padding
        let headerHeight = BoxLayoutConstants.headerHeight
        let gapX = settings.boxIconGapX
        let gapY = settings.boxIconGapY
        let cellW = max(24, settings.boxFilenameWidth)
        let cellH = cellHeight(for: settings)
        let cols = BoxLayoutConstants.minimumColumns
        let rows = BoxLayoutConstants.minimumRows
        let width = pad * 2 + CGFloat(cols) * cellW + CGFloat(cols - 1) * gapX
        let height = headerHeight + BoxLayoutConstants.headerContentGap + pad
            + CGFloat(rows) * cellH + CGFloat(rows - 1) * gapY
        return CGSize(width: width, height: height)
    }

    /// 根据拖放点计算插入槽位（0...itemCount）
    public static func insertionIndex(
        for point: CGPoint,
        metrics: BoxLayoutMetrics,
        gapX: CGFloat,
        gapY: CGFloat
    ) -> Int {
        guard !metrics.items.isEmpty else { return 0 }
        let count = metrics.items.count

        for frame in metrics.items {
            let hit = CGRect(
                x: frame.cell.minX - gapX / 2,
                y: frame.cell.minY - gapY / 2,
                width: frame.cell.width + gapX,
                height: frame.cell.height + gapY
            )
            if hit.contains(point) {
                return point.x < frame.cell.midX ? frame.index : frame.index + 1
            }
        }

        // 空白区域：找最近的格子
        var nearest = metrics.items[0]
        var bestDistance = CGFloat.greatestFiniteMagnitude
        for frame in metrics.items {
            let dx = point.x - frame.cell.midX
            let dy = point.y - frame.cell.midY
            let d = dx * dx + dy * dy
            if d < bestDistance {
                bestDistance = d
                nearest = frame
            }
        }

        if point.y > nearest.cell.maxY {
            return count
        }
        if point.x < nearest.cell.midX {
            return nearest.index
        }
        return min(nearest.index + 1, count)
    }
}