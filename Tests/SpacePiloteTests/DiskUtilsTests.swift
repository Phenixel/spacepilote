import XCTest
@testable import SpacePilote

final class DiskUtilsTests: XCTestCase {

    func testFormatBytes_bytes() {
        XCTAssertEqual(DiskUtils.formatBytes(0), "0 B")
        XCTAssertEqual(DiskUtils.formatBytes(512), "512 B")
        XCTAssertEqual(DiskUtils.formatBytes(1023), "1023 B")
    }

    func testFormatBytes_kilobytes() {
        XCTAssertEqual(DiskUtils.formatBytes(1024), "1.0 KB")
        XCTAssertEqual(DiskUtils.formatBytes(1536), "1.5 KB")
    }

    func testFormatBytes_megabytes() {
        XCTAssertEqual(DiskUtils.formatBytes(1024 * 1024), "1.0 MB")
        XCTAssertEqual(DiskUtils.formatBytes(1024 * 1024 * 250 + 1024 * 512), "250.5 MB")
    }

    func testFormatBytes_gigabytes() {
        XCTAssertEqual(DiskUtils.formatBytes(Int64(1024) * 1024 * 1024 * 7), "7.0 GB")
    }

    func testExpandTilde() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        XCTAssertEqual(DiskUtils.expandTilde("~/foo"), home + "/foo")
        XCTAssertEqual(DiskUtils.expandTilde("/absolute/path"), "/absolute/path")
        XCTAssertEqual(DiskUtils.expandTilde("relative"), "relative")
    }

    func testFolderSize_emptyDir() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("spacepilote-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let size = DiskUtils.folderSize(tmp.path)
        // An empty directory still occupies a few blocks on APFS.
        XCTAssertGreaterThanOrEqual(size, 0)
        XCTAssertLessThan(size, 1024 * 1024)  // sanity
    }

    func testFolderSize_withFile() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("spacepilote-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let payload = Data(repeating: 0x41, count: 100_000)  // 100 KB
        try payload.write(to: tmp.appendingPathComponent("data.bin"))

        let size = DiskUtils.folderSize(tmp.path)
        XCTAssertGreaterThanOrEqual(size, 100_000)
    }

    func testFolderSize_nonExistent() {
        XCTAssertEqual(DiskUtils.folderSize("/no/such/path/12345abc"), 0)
    }

    func testListChildren() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("spacepilote-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        try FileManager.default.createDirectory(at: tmp.appendingPathComponent("a"), withIntermediateDirectories: true)
        try Data().write(to: tmp.appendingPathComponent("b.txt"))

        let children = DiskUtils.listChildren(tmp.path)
        XCTAssertEqual(children.count, 2)
        XCTAssertTrue(children.contains { $0.hasSuffix("/a") })
        XCTAssertTrue(children.contains { $0.hasSuffix("/b.txt") })
    }
}
