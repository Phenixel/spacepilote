import XCTest
@testable import SpacePilote

final class PieChartTests: XCTestCase {

    func testSlicesGroupsTail() {
        let items: [(label: String, value: Int64)] = [
            ("A", 1000), ("B", 500), ("C", 300), ("D", 200), ("E", 100),
            ("F", 50), ("G", 30), ("H", 20)
        ]
        let slices = PieChart.slices(from: items, topN: 4)
        XCTAssertEqual(slices.count, 5)  // top 4 + "Autre"
        XCTAssertEqual(slices.last?.label, "Autre")
        let tailSum = slices.last!.value
        XCTAssertEqual(tailSum, 100 + 50 + 30 + 20)
    }

    func testSlicesDropsZeros() {
        let items: [(label: String, value: Int64)] = [
            ("A", 100), ("B", 0), ("C", 50)
        ]
        let slices = PieChart.slices(from: items, topN: 6)
        XCTAssertFalse(slices.contains(where: { $0.value == 0 }))
    }

    func testRenderReturnsRequestedSize() {
        let items: [(label: String, value: Int64)] = [("A", 100), ("B", 200)]
        let slices = PieChart.slices(from: items)
        let (donut, _) = PieChart.render(slices: slices, rows: 11, cols: 30, innerRatio: 0.4)
        XCTAssertEqual(donut.count, 11)
    }

    func testRenderHandlesEmpty() {
        let (donut, legend) = PieChart.render(slices: [], rows: 5, cols: 10)
        XCTAssertEqual(donut.count, 5)
        XCTAssertTrue(legend.isEmpty)
    }

    func testRenderHandlesZeroTotal() {
        // All-zero slices: shouldn't crash; should produce blank lines.
        let slices = [PieSlice(label: "X", value: 0, color: .red)]
        let (donut, _) = PieChart.render(slices: slices, rows: 5, cols: 10)
        XCTAssertEqual(donut.count, 5)
    }
}
