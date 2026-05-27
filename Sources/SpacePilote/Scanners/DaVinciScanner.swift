import Foundation

struct DaVinciScanner: Scanner {
    let id = "davinci"
    let displayName = "DaVinci Resolve"

    func scan(config: AppConfig) -> CleanCategory? {
        let base = DiskUtils.expandTilde("~/Library/Application Support/Blackmagic Design")
        let altBase = DiskUtils.expandTilde("~/Library/Application Support/BlackmagicDesign")
        let candidates = [base, altBase]
            .filter { FileManager.default.fileExists(atPath: $0) }

        // Specifically target known cache subdirs to avoid wiping projects.
        var items: [CleanItem] = []
        for base in candidates {
            for sub in [
                "DaVinci Resolve/CacheClip",
                "DaVinci Resolve/GalleryStillsCache",
                "DaVinci Resolve/Fusion/Cache",
                "DaVinci Resolve/Optimized Media",
                "DaVinci Resolve/Proxy"
            ] {
                let p = (base as NSString).appendingPathComponent(sub)
                let size = DiskUtils.folderSize(p)
                if size > 0 {
                    items.append(CleanItem(path: p, sizeBytes: size, label: sub))
                }
            }
        }

        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .aggressive,
            description: "Caches DaVinci Resolve (jamais les projets utilisateur)",
            safetyReason: "Caches optimisés/proxy/galerie regénérés au besoin par DaVinci. Les projets utilisateur sont préservés mais nécessiteront un nouveau rendu des optimized media (peut être long sur de gros projets).",
            items: items,
            requiresExplicitConfirmation: true,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
