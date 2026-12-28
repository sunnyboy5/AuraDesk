import Foundation
import CoreGraphics

/// 窗口吸附计算：拖动/缩放收纳盒时贴近屏幕边缘或其他收纳盒
public enum SnapEngine {

    /// 计算拖动后的窗口原点：优先吸附到最近的屏幕边缘/其他收纳盒边缘（阈值内）
    /// 坐标系与 NSWindow.frame 一致（左下角为原点）
    public static func snapOrigin(
        proposed: CGPoint,
        size: CGSize,
        others: [CGRect],
        screens: [CGRect],
        threshold: CGFloat
    ) -> CGPoint {
        guard threshold > 0 else { return proposed }
        let width = size.width
        let height = size.height

        var xCandidates: [CGFloat] = []
        var yCandidates: [CGFloat] = []

        // 屏幕右/左边缘与水平居中
        for screen in screens {
            xCandidates.append(screen.minX)
            xCandidates.append(screen.maxX - width)
            xCandidates.append(screen.midX - width / 2)
            yCandidates.append(screen.minY)
            yCandidates.append(screen.maxY - height)
            yCandidates.append(screen.midY - height / 2)
        }

        // 其他收纳盒：左对左、右对左、左对右、右对右、水平居中
        for other in others {
            xCandidates.append(other.minX)
            xCandidates.append(other.maxX)
            xCandidates.append(other.maxX - width)
            xCandidates.append(other.minX - width)
            xCandidates.append(other.midX - width / 2)

            yCandidates.append(other.minY)
            yCandidates.append(other.maxY)
            yCandidates.append(other.maxY - height)
            yCandidates.append(other.minY - height)
            yCandidates.append(other.midY - height / 2)
        }

        let x = snapValue(proposed.x, candidates: xCandidates, threshold: threshold)
        let y = snapValue(proposed.y, candidates: yCandidates, threshold: threshold)
        return CGPoint(x: x, y: y)
    }

    /// 单轴吸附：找到距离 value 最近且在阈值内的候选值
    public static func snapValue(_ value: CGFloat, candidates: [CGFloat], threshold: CGFloat) -> CGFloat {
        var best: CGFloat = value
        var bestDelta = threshold + 1
        for candidate in candidates {
            let delta = abs(candidate - value)
            if delta <= threshold && delta < bestDelta {
                bestDelta = delta
                best = candidate
            }
        }
        return best
    }

    /// 计算一维边缘吸附后的值（用于自由缩放时右边缘/下边缘的对齐）
    public static func snapAxisValue(_ value: CGFloat, candidates: [CGFloat], threshold: CGFloat) -> CGFloat {
        snapValue(value, candidates: candidates, threshold: threshold)
    }
}