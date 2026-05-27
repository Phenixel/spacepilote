import XCTest
@testable import SpacePilote

final class BarRendererTests: XCTestCase {

    func testZeroMax() {
        // Avoid division by zero — should return only empty blocks.
        let bar = BarRenderer.bar(value: 100, max: 0, width: 10)
        XCTAssertEqual(bar.count, 10)
        XCTAssertTrue(bar.allSatisfy { $0 == "░" })
    }

    func testFullBar() {
        let bar = BarRenderer.bar(value: 100, max: 100, width: 10)
        XCTAssertTrue(bar.allSatisfy { $0 == "█" })
    }

    func testEmptyBar() {
        let bar = BarRenderer.bar(value: 0, max: 100, width: 10)
        XCTAssertTrue(bar.allSatisfy { $0 == "░" })
    }

    func testHalfBar() {
        let bar = BarRenderer.bar(value: 50, max: 100, width: 10)
        let filled = bar.filter { $0 == "█" }.count
        XCTAssertEqual(filled, 5)
    }

    func testValueExceedsMax() {
        // Shouldn't crash or render >width chars.
        let bar = BarRenderer.bar(value: 200, max: 100, width: 10)
        XCTAssertEqual(bar.count, 10)
    }

    func testZeroWidth() {
        let bar = BarRenderer.bar(value: 50, max: 100, width: 0)
        XCTAssertEqual(bar, "")
    }
}

final class ProgressBarTests: XCTestCase {

    func testLineContainsCount() {
        let line = ProgressBar.line(current: 3, total: 10, label: "Xcode", width: 20)
        XCTAssertTrue(line.contains("3/10"))
        XCTAssertTrue(line.contains("Xcode"))
    }

    func testLineHandlesZeroTotal() {
        // Defensive: 0/0 must not crash with division by zero.
        let line = ProgressBar.line(current: 0, total: 0, label: "init", width: 10)
        XCTAssertFalse(line.isEmpty)
    }

    func testLongLabelTruncated() {
        let label = String(repeating: "X", count: 200)
        let line = ProgressBar.line(current: 1, total: 10, label: label, width: 10)
        // The truncation logic caps the visible label at 30 chars
        XCTAssertFalse(line.contains(label))
    }
}
