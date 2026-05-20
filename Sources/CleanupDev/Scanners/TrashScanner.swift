import Foundation

struct TrashScanner: Scanner {
    let id = "trash"
    let displayName = "Corbeille"

    func scan(config: AppConfig) -> CleanCategory? {
        let path = DiskUtils.expandTilde("~/.Trash")
        let size = DiskUtils.folderSize(path)
        guard size > 0 else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Contenu de la Corbeille système",
            items: [CleanItem(path: path, sizeBytes: size, label: "~/.Trash")],
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        progress("→ Vidage de la Corbeille")
        let before = category.totalBytes
        if mode == .dryRun {
            Logger.shared.log(.action, "Would empty Trash [\(DiskUtils.formatBytes(before))]")
            return before
        }
        Trash.emptyTrash()
        Logger.shared.log(.action, "Emptied Trash [\(DiskUtils.formatBytes(before))]")
        return before
    }
}
