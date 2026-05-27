import XCTest
@testable import SpacePilote

final class ConfigTests: XCTestCase {

    func testDefaultValues() {
        let c = AppConfig.default
        XCTAssertFalse(c.projectSearchPaths.isEmpty)
        XCTAssertGreaterThan(c.projectSearchMaxDepth, 0)
        XCTAssertGreaterThan(c.watch.thresholdGB, 0)
        XCTAssertGreaterThan(c.watch.intervalMinutes, 0)
    }

    func testCodableRoundtrip() throws {
        let original = AppConfig.default
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AppConfig.self, from: data)
        XCTAssertEqual(decoded.projectSearchPaths, original.projectSearchPaths)
        XCTAssertEqual(decoded.projectSearchMaxDepth, original.projectSearchMaxDepth)
        XCTAssertEqual(decoded.watch.thresholdGB, original.watch.thresholdGB)
        XCTAssertEqual(decoded.exclude, original.exclude)
    }

    func testCleanCategoryTotalBytes() {
        let items = [
            CleanItem(path: "/a", sizeBytes: 100),
            CleanItem(path: "/b", sizeBytes: 250),
            CleanItem(path: "/c", sizeBytes: 50)
        ]
        let cat = CleanCategory(
            id: "test",
            name: "Test",
            safety: .safe,
            description: "",
            items: items,
            scannerToken: "test"
        )
        XCTAssertEqual(cat.totalBytes, 400)
    }

    func testScanReportTotals() {
        let safe = CleanCategory(
            id: "s", name: "S", safety: .safe, description: "",
            items: [CleanItem(path: "/a", sizeBytes: 100)],
            scannerToken: "s"
        )
        let aggr = CleanCategory(
            id: "a", name: "A", safety: .aggressive, description: "",
            items: [CleanItem(path: "/b", sizeBytes: 200)],
            scannerToken: "a"
        )
        let report = ScanReport(categories: [safe, aggr], generatedAt: Date())
        XCTAssertEqual(report.totalScanned, 300)
        XCTAssertEqual(report.totalFreeableSafe, 100)
        XCTAssertEqual(report.totalFreeableAggressive, 300)
        XCTAssertEqual(report.sortedBySize.first?.id, "a")
    }
}
