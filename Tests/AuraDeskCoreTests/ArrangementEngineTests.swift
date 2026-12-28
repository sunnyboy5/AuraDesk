import XCTest
@testable import AuraDeskCore

final class ArrangementEngineTests: XCTestCase {

    func testArrangeAlignsRowsAndColumns() {
        let a = UUID()
        let b = UUID()
        let c = UUID()
        let inputs = [
            BoxArrangementInput(id: a, frame: CGRect(x: 1200, y: 600, width: 300, height: 300)),
            BoxArrangementInput(id: b, frame: CGRect(x: 1500, y: 600, width: 300, height: 300)),
            BoxArrangementInput(id: c, frame: CGRect(x: 1250, y: 250, width: 284, height: 368))
        ]
        let visible = CGRect(x: 0, y: 0, width: 2000, height: 1200)
        let result = BoxArrangementEngine.arrange(boxes: inputs, visibleFrame: visible)

        // 第一行：a、b（从左到右），顶边对齐，x 间隔 = 列宽 300 + 间距 20
        guard let fa = result[a], let fb = result[b], let fc = result[c] else {
            return XCTFail("缺少排列结果")
        }
        XCTAssertEqual(fa.maxY, fb.maxY, accuracy: 0.001)
        XCTAssertEqual(fa.minX, 1200, accuracy: 0.001)
        XCTAssertEqual(fb.minX, 1520, accuracy: 0.001)
        XCTAssertEqual(fa.size, CGSize(width: 300, height: 300))
        XCTAssertEqual(fb.size, CGSize(width: 300, height: 300))

        // 第二行：c，与第一行左对齐，行高 = 最高盒高 368
        XCTAssertEqual(fc.minX, fa.minX, accuracy: 0.001)
        XCTAssertEqual(fc.maxY, fa.maxY - 368 - 20, accuracy: 0.001)
        XCTAssertEqual(fc.size, CGSize(width: 284, height: 368))

        // 全部在可见区域内
        for frame in result.values {
            XCTAssertTrue(visible.contains(frame), "排列结果超出可见区域：\(frame)")
        }
    }

    func testArrangeReadingOrderSortsByRowThenX() {
        let topRight = UUID()
        let topLeft = UUID()
        let bottom = UUID()
        let inputs = [
            BoxArrangementInput(id: bottom, frame: CGRect(x: 100, y: 100, width: 300, height: 300)),
            BoxArrangementInput(id: topRight, frame: CGRect(x: 500, y: 800, width: 300, height: 300)),
            BoxArrangementInput(id: topLeft, frame: CGRect(x: 100, y: 800, width: 300, height: 300))
        ]
        // 屏幕宽度只放得下两列，验证顺序为：第一行左、右，第二行左
        let visible = CGRect(x: 0, y: 0, width: 800, height: 1000)
        let result = BoxArrangementEngine.arrange(boxes: inputs, visibleFrame: visible)
        XCTAssertEqual(result[topLeft]?.minX, 100)
        XCTAssertEqual(result[topRight]?.minX, 420)
        XCTAssertEqual(result[bottom]?.minX, 100)
        XCTAssertLessThan(result[bottom]!.maxY, result[topLeft]!.maxY)
        for frame in result.values {
            XCTAssertTrue(visible.contains(frame), "排列结果超出可见区域：\(frame)")
        }
    }

    func testArrangeEmptyReturnsEmpty() {
        let result = BoxArrangementEngine.arrange(boxes: [], visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 800))
        XCTAssertTrue(result.isEmpty)
    }

    func testMatchedDimensionSnapsToClosestCandidate() {
        XCTAssertEqual(BoxLayoutEngine.matchedDimension(proposed: 296, candidates: [300, 368], threshold: 8), 300)
        XCTAssertEqual(BoxLayoutEngine.matchedDimension(proposed: 361, candidates: [300, 368], threshold: 8), 368)
        XCTAssertNil(BoxLayoutEngine.matchedDimension(proposed: 284, candidates: [300, 368], threshold: 8))
        XCTAssertNil(BoxLayoutEngine.matchedDimension(proposed: 300, candidates: [300], threshold: 0))
    }
}