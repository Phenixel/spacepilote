import Foundation

struct JetBrainsScanner: Scanner {
    let id = "jetbrains"
    let displayName = "JetBrains caches"

    func scan(config: AppConfig) -> CleanCategory? {
        let caches = DiskUtils.expandTilde("~/Library/Caches/JetBrains")
        let logs = DiskUtils.expandTilde("~/Library/Logs/JetBrains")
        var items: [CleanItem] = []
        let cachesSize = DiskUtils.folderSize(caches)
        if cachesSize > 0 { items.append(CleanItem(path: caches, sizeBytes: cachesSize, label: "Caches/JetBrains")) }
        let logsSize = DiskUtils.folderSize(logs)
        if logsSize > 0 { items.append(CleanItem(path: logs, sizeBytes: logsSize, label: "Logs/JetBrains")) }
        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Caches et logs JetBrains (IntelliJ, Android Studio, etc.)",
            safetyReason: "Caches d'indexation reconstruits au prochain lancement de l'IDE (le premier démarrage peut être plus lent).",
            items: items,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        // Wipe contents, keep parent dirs.
        var freed: Int64 = 0
        for item in category.items {
            progress("→ \(item.label ?? item.path)")
            for child in DiskUtils.listChildren(item.path) {
                let s = DiskUtils.folderSize(child)
                do {
                    try Trash.delete(child, mode: mode)
                    freed += s
                } catch {
                    Logger.shared.log(.error, "Failed \(child): \(error.localizedDescription)")
                }
            }
        }
        Logger.shared.log(.action, "JetBrains cleaned [\(DiskUtils.formatBytes(freed))]")
        return freed
    }
}
