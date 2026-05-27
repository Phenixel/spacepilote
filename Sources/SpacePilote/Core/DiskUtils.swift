import Foundation

enum DiskUtils {
    static func folderSize(_ path: String) -> Int64 {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &isDir) else { return 0 }

        let result = Shell.run("/usr/bin/du", args: ["-sk", "--", path])
        guard result.exitCode == 0 else { return 0 }

        let firstLine = result.stdout.split(separator: "\n").first ?? ""
        let kilobytes = firstLine.split(separator: "\t").first ?? firstLine.split(separator: " ").first ?? ""
        guard let kb = Int64(kilobytes.trimmingCharacters(in: .whitespaces)) else { return 0 }
        return kb * 1024
    }

    static func aggregateSize(_ paths: [String]) -> Int64 {
        paths.reduce(0) { $0 + folderSize($1) }
    }

    static func formatBytes(_ bytes: Int64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var size = Double(bytes)
        var unit = 0
        while size >= 1024 && unit < units.count - 1 {
            size /= 1024
            unit += 1
        }
        if unit == 0 {
            return "\(Int64(size)) \(units[unit])"
        }
        return String(format: "%.1f %@", size, units[unit])
    }

    static func expandTilde(_ path: String) -> String {
        if path.hasPrefix("~") {
            let home = FileManager.default.homeDirectoryForCurrentUser.path
            return home + path.dropFirst()
        }
        return path
    }

    static func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: expandTilde(path))
    }

    static func listChildren(_ path: String) -> [String] {
        let expanded = expandTilde(path)
        guard let entries = try? FileManager.default.contentsOfDirectory(atPath: expanded) else {
            return []
        }
        return entries.map { (expanded as NSString).appendingPathComponent($0) }
    }
}
