import XCTest
@testable import SpacePilote

final class ShellTests: XCTestCase {

    func testRunEcho() {
        let result = Shell.run("/bin/echo", args: ["hello world"])
        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(result.stdout.trimmingCharacters(in: .whitespacesAndNewlines), "hello world")
    }

    func testRunNonExistentBinary() {
        let result = Shell.run("/no/such/binary/here", args: [])
        XCTAssertNotEqual(result.exitCode, 0)
    }

    func testWhichSucceeds() {
        let path = Shell.which("ls")
        XCTAssertNotNil(path)
        XCTAssertTrue(path?.hasSuffix("/ls") ?? false)
    }

    func testWhichFails() {
        XCTAssertNil(Shell.which("xyz-nonexistent-binary-9999"))
    }
}
