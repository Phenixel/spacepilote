import XCTest
@testable import SpacePilote

final class ProjectDetectorTests: XCTestCase {

    private var root: URL!

    override func setUpWithError() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("spacepilote-pd-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        if let root = root {
            try? FileManager.default.removeItem(at: root)
        }
    }

    private func touch(_ relativePath: String) throws {
        let url = root.appendingPathComponent(relativePath)
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try Data().write(to: url)
    }

    private func mkdir(_ relativePath: String) throws {
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent(relativePath),
            withIntermediateDirectories: true
        )
    }

    func testDetectFlutterProject() throws {
        try touch("my-app/pubspec.yaml")
        try mkdir("my-app/.dart_tool")

        let projects = ProjectDetector.findProjects(
            in: [root.path],
            maxDepth: 4,
            exclude: []
        )
        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(projects.first?.kind, .flutter)
    }

    func testDetectNodeProject() throws {
        try touch("web/package.json")
        try mkdir("web/node_modules/foo")

        let projects = ProjectDetector.findProjects(in: [root.path], maxDepth: 4, exclude: [])
        XCTAssertEqual(projects.count, 1)
        let project = try XCTUnwrap(projects.first)
        XCTAssertEqual(project.kind, .node)
        XCTAssertNotNil(project.nodeModulesPath)
    }

    func testDetectAndroidProject() throws {
        try touch("backend/build.gradle")

        let projects = ProjectDetector.findProjects(in: [root.path], maxDepth: 4, exclude: [])
        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(projects.first?.kind, .android)
    }

    func testMixedProject() throws {
        try touch("mobile/pubspec.yaml")
        try touch("mobile/package.json")

        let projects = ProjectDetector.findProjects(in: [root.path], maxDepth: 4, exclude: [])
        XCTAssertEqual(projects.first?.kind, .mixed)
    }

    func testStopsDescentAtMarker() throws {
        // Outer project has pubspec; nested project below shouldn't be picked up
        // because we stop descent inside a detected project.
        try touch("outer/pubspec.yaml")
        try touch("outer/inner/package.json")

        let projects = ProjectDetector.findProjects(in: [root.path], maxDepth: 6, exclude: [])
        XCTAssertEqual(projects.count, 1)
        XCTAssertEqual(projects.first?.kind, .flutter)
    }

    func testRespectsMaxDepth() throws {
        try touch("a/b/c/d/e/pubspec.yaml")

        let shallow = ProjectDetector.findProjects(in: [root.path], maxDepth: 2, exclude: [])
        XCTAssertEqual(shallow.count, 0)

        let deep = ProjectDetector.findProjects(in: [root.path], maxDepth: 6, exclude: [])
        XCTAssertEqual(deep.count, 1)
    }

    func testRespectsExclude() throws {
        try touch("skip-me/pubspec.yaml")
        try touch("keep-me/pubspec.yaml")

        let excludedPath = root.appendingPathComponent("skip-me").path
        let projects = ProjectDetector.findProjects(
            in: [root.path],
            maxDepth: 4,
            exclude: [excludedPath]
        )
        XCTAssertEqual(projects.count, 1)
        XCTAssertTrue(projects.first?.rootPath.hasSuffix("/keep-me") ?? false)
    }

    func testSkipsHiddenAndKnownNoiseDirs() throws {
        // pubspec under a .git or node_modules dir should not be discovered.
        try touch(".git/pubspec.yaml")
        try touch("node_modules/foo/pubspec.yaml")
        try touch("real/pubspec.yaml")

        let projects = ProjectDetector.findProjects(in: [root.path], maxDepth: 4, exclude: [])
        XCTAssertEqual(projects.count, 1)
        XCTAssertTrue(projects.first?.rootPath.hasSuffix("/real") ?? false)
    }
}
