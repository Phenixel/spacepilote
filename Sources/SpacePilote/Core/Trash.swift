import Foundation

enum DeletionMode {
    case trash
    case hard
    case dryRun
}

enum Trash {
    static func delete(_ path: String, mode: DeletionMode) throws {
        let url = URL(fileURLWithPath: DiskUtils.expandTilde(path))
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        switch mode {
        case .dryRun:
            return
        case .trash:
            var resulting: NSURL?
            try FileManager.default.trashItem(at: url, resultingItemURL: &resulting)
        case .hard:
            try FileManager.default.removeItem(at: url)
        }
    }

    static func emptyTrash() {
        let script = """
        tell application \"Finder\"
            empty trash
        end tell
        """
        Shell.run("/usr/bin/osascript", args: ["-e", script])
    }
}
