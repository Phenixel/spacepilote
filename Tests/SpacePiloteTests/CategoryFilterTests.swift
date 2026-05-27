import XCTest
@testable import SpacePilote

final class CategoryFilterTests: XCTestCase {

    private let items = [
        CleanItem(path: "/a", sizeBytes: 100, label: "a"),
        CleanItem(path: "/b", sizeBytes: 200, label: "b"),
        CleanItem(path: "/c", sizeBytes: 300, label: "c"),
        CleanItem(path: "/d", sizeBytes: 400, label: "d")
    ]

    private func makeCat(_ items: [CleanItem]) -> CleanCategory {
        CleanCategory(
            id: "test",
            name: "Test",
            safety: .aggressive,
            description: "",
            safetyReason: "test reason",
            items: items,
            scannerToken: "test"
        )
    }

    func testFilteredKeepsOnlySelectedIndices() {
        let cat = makeCat(items)
        let filtered = cat.filtered(by: [0, 2])
        XCTAssertEqual(filtered.items.count, 2)
        XCTAssertEqual(filtered.items[0].path, "/a")
        XCTAssertEqual(filtered.items[1].path, "/c")
        XCTAssertEqual(filtered.totalBytes, 400)
    }

    func testFilteredPreservesMetadata() {
        let cat = makeCat(items)
        let filtered = cat.filtered(by: [0])
        XCTAssertEqual(filtered.id, cat.id)
        XCTAssertEqual(filtered.name, cat.name)
        XCTAssertEqual(filtered.safety, cat.safety)
        XCTAssertEqual(filtered.safetyReason, "test reason")
        XCTAssertEqual(filtered.scannerToken, cat.scannerToken)
    }

    func testFilteredEmptyIndices() {
        let cat = makeCat(items)
        let filtered = cat.filtered(by: [])
        XCTAssertTrue(filtered.items.isEmpty)
        XCTAssertEqual(filtered.totalBytes, 0)
    }

    func testFilteredOutOfBoundsIgnored() {
        let cat = makeCat(items)
        let filtered = cat.filtered(by: [0, 99, 100])
        XCTAssertEqual(filtered.items.count, 1)
        XCTAssertEqual(filtered.items[0].path, "/a")
    }

    func testFilteredOrderStableBySortedIndex() {
        let cat = makeCat(items)
        // Set is unordered, but result should be deterministic by index order.
        let filtered = cat.filtered(by: [3, 0, 2])
        XCTAssertEqual(filtered.items.map { $0.path }, ["/a", "/c", "/d"])
    }

    func testDefaultSafetyReasonForSafe() {
        let cat = CleanCategory(
            id: "x", name: "X", safety: .safe, description: "",
            items: [], scannerToken: "x"
        )
        XCTAssertFalse(cat.safetyReason.isEmpty)
        XCTAssertTrue(cat.safetyReason.contains("regénéré") || cat.safetyReason.contains("usage"))
    }

    func testDefaultSafetyReasonForAggressive() {
        let cat = CleanCategory(
            id: "x", name: "X", safety: .aggressive, description: "",
            items: [], scannerToken: "x"
        )
        XCTAssertFalse(cat.safetyReason.isEmpty)
    }
}
