import Foundation

struct DetectedProject {
    enum Kind { case flutter, node, android, mixed }
    var rootPath: String
    var kind: Kind
    var nodeModulesPath: String?
    var buildDirs: [String]
}

enum ProjectDetector {
    private static let skipDirNames: Set<String> = [
        "node_modules", ".git", "Pods", "build", "DerivedData", ".dart_tool",
        ".gradle", ".idea", ".vscode", ".next", ".nuxt", "dist", ".cache",
        "Library", "Applications", "System", "private", "var", "tmp"
    ]

    static func findProjects(in roots: [String], maxDepth: Int, exclude: [String]) -> [DetectedProject] {
        var projects: [DetectedProject] = []
        let excludedExpanded = Set(exclude.map { DiskUtils.expandTilde($0) })

        for root in roots {
            let expanded = DiskUtils.expandTilde(root)
            guard FileManager.default.fileExists(atPath: expanded) else { continue }
            walk(path: expanded, depth: 0, maxDepth: maxDepth, exclude: excludedExpanded, into: &projects)
        }
        return projects
    }

    private static func walk(path: String, depth: Int, maxDepth: Int, exclude: Set<String>, into projects: inout [DetectedProject]) {
        if depth > maxDepth { return }
        if exclude.contains(path) { return }

        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(atPath: path) else { return }

        let hasPubspec = entries.contains("pubspec.yaml")
        let hasPackageJson = entries.contains("package.json")
        let hasGradle = entries.contains("build.gradle") || entries.contains("build.gradle.kts") || entries.contains("settings.gradle")

        if hasPubspec || hasPackageJson || hasGradle {
            let kind: DetectedProject.Kind
            if hasPubspec && (hasPackageJson || hasGradle) {
                kind = .mixed
            } else if hasPubspec {
                kind = .flutter
            } else if hasGradle {
                kind = .android
            } else {
                kind = .node
            }

            let nodeModulesPath: String? = {
                let candidate = (path as NSString).appendingPathComponent("node_modules")
                return fm.fileExists(atPath: candidate) ? candidate : nil
            }()

            var buildDirs: [String] = []
            for name in ["build", ".dart_tool", "ios/Pods", "android/.gradle", "android/build", "android/app/build"] {
                let candidate = (path as NSString).appendingPathComponent(name)
                if fm.fileExists(atPath: candidate) {
                    buildDirs.append(candidate)
                }
            }

            projects.append(DetectedProject(rootPath: path, kind: kind, nodeModulesPath: nodeModulesPath, buildDirs: buildDirs))
            return
        }

        for entry in entries {
            if skipDirNames.contains(entry) { continue }
            if entry.hasPrefix(".") { continue }
            let full = (path as NSString).appendingPathComponent(entry)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue else { continue }
            walk(path: full, depth: depth + 1, maxDepth: maxDepth, exclude: exclude, into: &projects)
        }
    }
}
