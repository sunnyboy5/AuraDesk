import XCTest
@testable import AuraDeskCore

final class SnapEngineTests: XCTestCase {

    func testSnapToScreenEdge() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(width: 300, height: 300)
        let snapped = SnapEngine.snapOrigin(
            proposed: CGPoint(x: 5, y: 596),
            size: size,
            others: [],
            screens: [screen],
            threshold: 16
        )
        XCTAssertEqual(snapped.x, 0, accuracy: 0.001)
        XCTAssertEqual(snapped.y, 600, accuracy: 0.001)
    }

    func testDoesNotSnapBeyondThreshold() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(width: 300, height: 300)
        let snapped = SnapEngine.snapOrigin(
            proposed: CGPoint(x: 30, y: 500),
            size: size,
            others: [],
            screens: [screen],
            threshold: 16
        )
        XCTAssertEqual(snapped.x, 30, accuracy: 0.001)
        XCTAssertEqual(snapped.y, 500, accuracy: 0.001)
    }

    func testSnapToOtherBoxEdges() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let other = CGRect(x: 500, y: 300, width: 300, height: 200)
        let size = CGSize(width: 300, height: 300)
        let snapped = SnapEngine.snapOrigin(
            proposed: CGPoint(x: 505, y: 195),
            size: size,
            others: [other],
            screens: [screen],
            threshold: 16
        )
        // 左边对齐 other.minX；上边对齐 other.maxY
        XCTAssertEqual(snapped.x, 500, accuracy: 0.001)
        XCTAssertEqual(snapped.y, 200, accuracy: 0.001)
    }

    func testSnapAxisValue() {
        XCTAssertEqual(
            SnapEngine.snapAxisValue(1003, candidates: [1000, 900, 1200], threshold: 16),
            1000,
            accuracy: 0.001
        )
        XCTAssertEqual(
            SnapEngine.snapAxisValue(1010, candidates: [1000, 900], threshold: 4),
            1010,
            accuracy: 0.001
        )
    }
}