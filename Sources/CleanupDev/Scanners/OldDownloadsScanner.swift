import Foundation

struct OldDownloadsScanner: Scanner {
    let id = "old-downloads"
    let displayName = "Vieux téléchargements (>90j)"

    private let ageThreshold: TimeInterval = 90 * 24 * 3600
    private let minItemSize: Int64 = 5 * 1024 * 1024  // 5 MB

    func scan(config: AppConfig) -> CleanCategory? {
        let downloads = DiskUtils.expandTilde("~/Downloads")
        guard FileManager.default.fileExists(atPath: downloads) else { return nil }

        let cutoff = Date().addingTimeInterval(-ageThreshold)
        var items: [CleanItem] = []

        for entry in DiskUtils.listChildren(downloads) {
            let name = (entry as NSString).lastPathComponent
            if name.hasPrefix(".") { continue }
            let attrs = (try? FileManager.default.attributesOfItem(atPath: entry)) ?? [:]
            let mtime = (attrs[.modificationDate] as? Date) ?? Date()
            guard mtime < cutoff else { continue }
            let size = DiskUtils.folderSize(entry)
            guard size >= minItemSize else { continue }

            let df = DateFormatter()
            df.dateFormat = "yyyy-MM-dd"
            let label = "\(name) (\(df.string(from: mtime)))"
            items.append(CleanItem(path: entry, sizeBytes: size, label: label))
        }

        items.sort { $0.sizeBytes > $1.sizeBytes }
        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .aggressive,
            description: "Fichiers de ~/Downloads plus vieux que 90j (>5 MB)",
            safetyReason: "⚠ Fichiers téléchargés depuis plus de 90 jours, mais pouvant être importants (installeurs, archives perso, documents). Utilise la vue détail (entrée) pour cocher/décocher individuellement chaque fichier.",
            items: items,
            requiresExplicitConfirmation: true,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
