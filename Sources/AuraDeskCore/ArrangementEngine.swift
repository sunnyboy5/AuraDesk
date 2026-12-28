import Foundation
import CoreGraphics

/// 一键对齐排列所有收纳盒的纯计算逻辑（Cocoa 坐标：左下角原点）
public struct BoxArrangementInput: Equatable, Sendable {
    public let id: UUID
    public let frame: CGRect

    public init(id: UUID, frame: CGRect) {
        self.id = id
        self.frame = frame
    }
}

public enum BoxArrangementEngine {

    /// 按当前大致位置（从上到下、从左到右）把所有收纳盒排成整齐网格：
    /// 列宽取最宽盒宽、行高取最高盒高；同一行顶边对齐、同一列左边对齐。
    /// 排列尽量以现有区域的左上角为锚点，并限制在屏幕可见区域内。
    public static func arrange(
        boxes: [BoxArrangementInput],
        visibleFrame: CGRect,
        margin: CGFloat = 40,
        spacing: CGFloat = 20
    ) -> [UUID: CGRect] {
        guard !boxes.isEmpty else { return [:] }

        // 先按顶边从上到下排序，把顶边相差 80pt 以内的视为同一行，行内按 x 从左到右排列
        let byTop = boxes.sorted { a, b in
            if a.frame.maxY != b.frame.maxY { return a.frame.maxY > b.frame.maxY }
            return a.frame.minX < b.frame.minX
        }
        var rows: [[BoxArrangementInput]] = []
        for box in byTop {
            if let last = rows.last, let first = last.first, abs(first.frame.maxY - box.frame.maxY) <= 80 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        let ordered = rows.flatMap { $0.sorted { $0.frame.minX < $1.frame.minX } }

        let cellWidth = boxes.map { $0.frame.width }.max() ?? 300
        let cellHeight = boxes.map { $0.frame.height }.max() ?? 300
        let usableWidth = max(cellWidth, visibleFrame.width - margin * 2)
        let maxCols = max(1, Int(floor((usableWidth + spacing) / (cellWidth + spacing))))

        let minX = boxes.map { $0.frame.minX }.min() ?? visibleFrame.minX
        let maxTop = boxes.map { $0.frame.maxY }.max() ?? visibleFrame.maxY
        let latestLeft = visibleFrame.maxX - margin - cellWidth
        let earliestLeft = visibleFrame.minX + margin
        let anchorX = min(max(minX, earliestLeft), max(earliestLeft, latestLeft))
        let fitCols = max(1, Int(floor((visibleFrame.maxX - margin - anchorX + spacing) / (cellWidth + spacing))))
        let columns = min(maxCols, fitCols)

        let rowsCount = Int(ceil(Double(ordered.count) / Double(columns)))
        let totalHeight = CGFloat(rowsCount) * cellHeight + CGFloat(rowsCount - 1) * spacing
        let maxTopBound = visibleFrame.maxY - margin
        var anchorTop = min(maxTop, maxTopBound)
        if anchorTop - totalHeight < visibleFrame.minY + margin {
            anchorTop = visibleFrame.minY + margin + totalHeight
        }
        anchorTop = min(anchorTop, maxTopBound)

        var result: [UUID: CGRect] = [:]
        result.reserveCapacity(ordered.count)
        for (index, box) in ordered.enumerated() {
            let col = index % columns
            let row = index / columns
            let x = anchorX + CGFloat(col) * (cellWidth + spacing)
            let topEdge = anchorTop - CGFloat(row) * (cellHeight + spacing)
            result[box.id] = CGRect(x: x, y: topEdge - box.frame.height, width: box.frame.width, height: box.frame.height)
        }
        return result
    }
}

public extension BoxLayoutEngine {
    /// 缩放时让宽/高吸附到其他收纳盒的尺寸，便于把多个盒子调成统一大小
    static func matchedDimension(proposed: CGFloat, candidates: [CGFloat], threshold: CGFloat) -> CGFloat? {
        guard threshold > 0 else { return nil }
        var best: CGFloat?
        var bestDelta = threshold + 1
        for candidate in candidates {
            let delta = abs(proposed - candidate)
            if delta <= threshold && delta < bestDelta {
                best = candidate
                bestDelta = delta
            }
        }
        return best
    }
}