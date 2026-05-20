import Foundation

struct iOSBackupScanner: Scanner {
    let id = "ios-backups"
    let displayName = "iOS device backups"

    func scan(config: AppConfig) -> CleanCategory? {
        let base = DiskUtils.expandTilde("~/Library/Application Support/MobileSync/Backup")
        guard FileManager.default.fileExists(atPath: base) else { return nil }

        var items: [CleanItem] = []
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        df.locale = Locale(identifier: "en_US_POSIX")

        for backup in DiskUtils.listChildren(base) {
            let size = DiskUtils.folderSize(backup)
            if size == 0 { continue }
            let attrs = try? FileManager.default.attributesOfItem(atPath: backup)
            let mtime = (attrs?[.modificationDate] as? Date).map { df.string(from: $0) } ?? "?"
            let name = (backup as NSString).lastPathComponent.prefix(8)
            items.append(CleanItem(path: backup, sizeBytes: size, label: "Backup \(name)… (\(mtime))"))
        }

        guard !items.isEmpty else { return nil }
        items.sort { $0.sizeBytes > $1.sizeBytes }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .aggressive,
            description: "Sauvegardes iOS locales — vérifier qu'iCloud Backup est actif avant de supprimer",
            safetyReason: "⚠ Sauvegardes locales d'iPhone/iPad. Si iCloud Backup n'est pas activé, supprimer ici peut signifier perdre la dernière sauvegarde de l'appareil. Vérifie Réglages > [Ton nom] > iCloud > Sauvegarde iCloud sur ton iPhone avant.",
            items: items,
            requiresExplicitConfirmation: true,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
