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
            safetyReason: "Vide définitivement la Corbeille. Cette action est irréversible — tu ne pourras pas récupérer les fichiers même en cliquant sur 'Remettre' dans le Finder.",
            items: [CleanItem(path: path, sizeBytes: size, label: "~/.Trash")],
            scannerToken: id
        )
    }

    func previewCommands(category: CleanCategory, mode: DeletionMode) -> [String] {
        if mode == .dryRun { return ["(dry-run) osascript: empty Finder trash"] }
        return ["osascript -e 'tell application \"Finder\" to empty trash'"]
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
