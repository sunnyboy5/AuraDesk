import XCTest
@testable import AuraDeskCore

final class LayoutEngineTests: XCTestCase {

    private func defaultSettings() -> AppSettings {
        AppSettings()
    }

    func testDefaultCellMetricsAndColumns() {
        let settings = defaultSettings()
        XCTAssertEqual(BoxLayoutEngine.labelHeight(for: settings), 17, accuracy: 0.001)
        XCTAssertEqual(BoxLayoutEngine.cellHeight(for: settings), 73, accuracy: 0.001)

        let m = BoxLayoutEngine.compute(
            size: CGSize(width: 300, height: 300),
            itemCount: 12,
            settings: settings,
            collapsed: false,
            titlePosition: .top
        )
        XCTAssertEqual(m.columns, 3)
        XCTAssertEqual(m.rows, 4)
        XCTAssertEqual(m.cellWidth, 84, accuracy: 0.001)
        XCTAssertEqual(m.cellHeight, 73, accuracy: 0.001)
        XCTAssertEqual(m.contentRect, CGRect(x: 10, y: 42, width: 280, height: 248))
        XCTAssertEqual(m.maxScroll, 68, accuracy: 0.001)

        let first = m.items[0]
        XCTAssertEqual(first.cell, CGRect(x: 18, y: 42, width: 84, height: 73))
        XCTAssertEqual(first.icon, CGRect(x: 34, y: 42, width: 52, height: 52))
        XCTAssertEqual(first.label, CGRect(x: 18, y: 98, width: 84, height: 17))

        let fourth = m.items[3]
        XCTAssertEqual(fourth.cell, CGRect(x: 18, y: 123, width: 84, height: 73))

        let last = m.items[11]
        XCTAssertEqual(last.cell, CGRect(x: 198, y: 285, width: 84, height: 73))

        XCTAssertEqual(m.menuButtonRect, CGRect(x: 266, y: 6, width: 24, height: 24))
        XCTAssertEqual(m.resizeHandleRect, CGRect(x: 282, y: 282, width: 18, height: 18))
    }

    func testScrollOffsetShiftsItems() {
        let settings = defaultSettings()
        let m = BoxLayoutEngine.compute(
            size: CGSize(width: 300, height: 300),
            itemCount: 12,
            settings: settings,
            collapsed: false,
            titlePosition: .top,
            scrollOffset: 68
        )
        XCTAssertEqual(m.items[0].cell.minY, -26, accuracy: 0.001)
        XCTAssertEqual(m.maxScroll, 68, accuracy: 0.001)
    }

    func testScrollOffsetIsClamped() {
        let settings = defaultSettings()
        let m = BoxLayoutEngine.compute(
            size: CGSize(width: 300, height: 300),
            itemCount: 3,
            settings: settings,
            collapsed: false,
            titlePosition: .top,
            scrollOffset: 500
        )
        XCTAssertEqual(m.maxScroll, 0, accuracy: 0.001)
        XCTAssertEqual(m.items[0].cell.minY, 42, accuracy: 0.001)
    }

    func testCollapsedMetrics() {
        let settings = defaultSettings()
        let m = BoxLayoutEngine.compute(
            size: CGSize(width: 300, height: 36),
            itemCount: 12,
            settings: settings,
            collapsed: true,
            titlePosition: .top
        )
        XCTAssertTrue(m.collapsed)
        XCTAssertTrue(m.items.isEmpty)
        XCTAssertEqual(m.headerRect, CGRect(x: 0, y: 0, width: 300, height: 36))
        XCTAssertEqual(m.menuButtonRect, CGRect(x: 266, y: 6, width: 24, height: 24))
        XCTAssertEqual(m.resizeHandleRect, .zero)
    }

    func testBottomTitlePositionSwapsInsets() {
        let settings = defaultSettings()
        let m = BoxLayoutEngine.compute(
            size: CGSize(width: 300, height: 300),
            itemCount: 1,
            settings: settings,
            collapsed: false,
            titlePosition: .bottom
        )
        XCTAssertEqual(m.headerRect, CGRect(x: 0, y: 264, width: 300, height: 36))
        XCTAssertEqual(m.contentRect, CGRect(x: 10, y: 10, width: 280, height: 248))
        XCTAssertEqual(m.menuButtonRect.minY, 264 + 6, accuracy: 0.001)
    }

    func testGridSnappedSize() {
        let settings = defaultSettings()
        let snapped = BoxLayoutEngine.gridSnappedSize(proposed: CGSize(width: 300, height: 300), settings: settings)
        XCTAssertEqual(snapped.width, 284, accuracy: 0.001)
        XCTAssertEqual(snapped.height, 287, accuracy: 0.001)

        let minSize = BoxLayoutEngine.minBoxSize(settings: settings)
        XCTAssertEqual(minSize.width, 194, accuracy: 0.001)
        XCTAssertEqual(minSize.height, 125, accuracy: 0.001)

        // 极小值不会小于最小尺寸
        let tiny = BoxLayoutEngine.gridSnappedSize(proposed: CGSize(width: 10, height: 10), settings: settings)
        XCTAssertEqual(tiny.width, 194, accuracy: 0.001)
        XCTAssertEqual(tiny.height, 125, accuracy: 0.001)
    }

    func testInsertionIndex() {
        let settings = defaultSettings()
        let m = BoxLayoutEngine.compute(
            size: CGSize(width: 300, height: 300),
            itemCount: 12,
            settings: settings,
            collapsed: false,
            titlePosition: .top
        )
        // 第 2 个格子（index 1）中心偏左 -> 插入到 1
        XCTAssertEqual(
            BoxLayoutEngine.insertionIndex(
                for: CGPoint(x: 110, y: 78),
                metrics: m,
                gapX: settings.boxIconGapX,
                gapY: settings.boxIconGapY
            ),
            1
        )
        // 第 2 个格子中心偏右 -> 插入到 2
        XCTAssertEqual(
            BoxLayoutEngine.insertionIndex(
                for: CGPoint(x: 190, y: 78),
                metrics: m,
                gapX: settings.boxIconGapX,
                gapY: settings.boxIconGapY
            ),
            2
        )
        // 最下方 -> 末尾
        XCTAssertEqual(
            BoxLayoutEngine.insertionIndex(
                for: CGPoint(x: 150, y: 400),
                metrics: m,
                gapX: settings.boxIconGapX,
                gapY: settings.boxIconGapY
            ),
            12
        )
    }

    func testEmptyMetrics() {
        let settings = defaultSettings()
        let m = BoxLayoutEngine.compute(
            size: CGSize(width: 300, height: 300),
            itemCount: 0,
            settings: settings,
            collapsed: false,
            titlePosition: .top
        )
        XCTAssertTrue(m.items.isEmpty)
        XCTAssertEqual(m.columns, 3)
        XCTAssertEqual(m.rows, 0)
        XCTAssertEqual(m.maxScroll, 0)
    }
}