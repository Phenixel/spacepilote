import XCTest
@testable import SpacePilote

final class PreviewCommandsTests: XCTestCase {

    private func makeCat(items: [CleanItem]) -> CleanCategory {
        CleanCategory(
            id: "t", name: "T", safety: .safe, description: "",
            items: items, scannerToken: "t"
        )
    }

    func testDefaultPreviewListsTrashCommands() {
        let scanner = JetBrainsScanner()
        let cat = makeCat(items: [
            CleanItem(path: "/foo", sizeBytes: 100, label: "foo"),
            CleanItem(path: "/bar", sizeBytes: 200, label: "bar")
        ])
        let trashCommands = scanner.previewCommands(category: cat, mode: .trash)
        XCTAssertEqual(trashCommands.count, 2)
        XCTAssertTrue(trashCommands[0].contains("Trash"))
        XCTAssertTrue(trashCommands[0].contains("foo"))
    }

    func testHardModeShowsRmRf() {
        let scanner = JetBrainsScanner()
        let cat = makeCat(items: [CleanItem(path: "/x", sizeBytes: 100, label: "x")])
        let cmds = scanner.previewCommands(category: cat, mode: .hard)
        XCTAssertTrue(cmds[0].contains("rm -rf"))
    }

    func testDryRunModeShowsDryRunPrefix() {
        let scanner = JetBrainsScanner()
        let cat = makeCat(items: [CleanItem(path: "/x", sizeBytes: 100, label: "x")])
        let cmds = scanner.previewCommands(category: cat, mode: .dryRun)
        XCTAssertTrue(cmds[0].contains("dry-run"))
    }

    func testDockerPreviewIsBulkCommand() {
        let cat = CleanCategory(
            id: "docker", name: "Docker", safety: .safe, description: "",
            items: [CleanItem(path: "/dummy", sizeBytes: 1000, label: "Docker")],
            scannerToken: "docker"
        )
        let cmds = DockerScanner().previewCommands(category: cat, mode: .trash)
        XCTAssertEqual(cmds.count, 1)
        // Either it's the real prune command or "(docker CLI absent)" depending on host.
        XCTAssertTrue(cmds[0].contains("docker") || cmds[0].contains("absent"))
    }

    func testTrashPreviewIsOsascript() {
        let cat = CleanCategory(
            id: "trash", name: "Trash", safety: .safe, description: "",
            items: [CleanItem(path: "/dummy", sizeBytes: 1000)],
            scannerToken: "trash"
        )
        let cmds = TrashScanner().previewCommands(category: cat, mode: .trash)
        XCTAssertEqual(cmds.count, 1)
        XCTAssertTrue(cmds[0].contains("osascript") || cmds[0].contains("Finder"))
    }

    func testSimulatorPreviewIsXcrun() {
        let cat = CleanCategory(
            id: "simulators", name: "Simulators", safety: .safe, description: "",
            items: [CleanItem(path: "/dummy", sizeBytes: 0)],
            scannerToken: "simulators"
        )
        let cmds = SimulatorScanner().previewCommands(category: cat, mode: .trash)
        XCTAssertEqual(cmds.count, 1)
        XCTAssertTrue(cmds[0].contains("xcrun simctl delete unavailable"))
    }

    func testTimeMachinePreviewPerSnapshot() {
        let items = [
            CleanItem(path: "2024-01-15-120000", sizeBytes: 0, label: "Snapshot 2024-01-15 12:00"),
            CleanItem(path: "2024-02-20-080000", sizeBytes: 0, label: "Snapshot 2024-02-20 08:00")
        ]
        let cat = CleanCategory(
            id: "timemachine", name: "TM", safety: .safe, description: "",
            items: items, scannerToken: "timemachine"
        )
        let cmds = TimeMachineScanner().previewCommands(category: cat, mode: .trash)
        XCTAssertEqual(cmds.count, 2)
        XCTAssertTrue(cmds[0].contains("tmutil deletelocalsnapshots 2024-01-15"))
        XCTAssertTrue(cmds[1].contains("tmutil deletelocalsnapshots 2024-02-20"))
    }
}
