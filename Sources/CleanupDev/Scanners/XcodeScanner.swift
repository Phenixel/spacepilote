import Foundation

struct XcodeScanner: Scanner {
    let id = "xcode"
    let displayName = "Xcode caches"

    private let targets: [(String, String, Bool)] = [
        ("~/Library/Developer/Xcode/DerivedData", "DerivedData", false),
        ("~/Library/Developer/Xcode/Archives", "Archives", true),
        ("~/Library/Developer/Xcode/iOS DeviceSupport", "iOS DeviceSupport", false),
        ("~/Library/Developer/Xcode/watchOS DeviceSupport", "watchOS DeviceSupport", false),
        ("~/Library/Developer/Xcode/tvOS DeviceSupport", "tvOS DeviceSupport", false),
        ("~/Library/Caches/com.apple.dt.Xcode", "Xcode Caches", false)
    ]

    func scan(config: AppConfig) -> CleanCategory? {
        var items: [CleanItem] = []
        var requiresExplicit = false
        for (path, label, explicit) in targets {
            let expanded = DiskUtils.expandTilde(path)
            let size = DiskUtils.folderSize(expanded)
            if size > 0 {
                items.append(CleanItem(path: expanded, sizeBytes: size, label: label))
                if explicit { requiresExplicit = true }
            }
        }
        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "DerivedData, Archives, DeviceSupport, Caches Xcode",
            safetyReason: "DerivedData et caches regénérés au prochain build (1–5 min selon le projet). Les Archives contiennent des builds release — confirmation explicite requise.",
            items: items,
            requiresExplicitConfirmation: requiresExplicit,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        var freed: Int64 = 0
        for item in category.items {
            progress("→ \(item.label ?? item.path)")
            let before = item.sizeBytes
            let children = DiskUtils.listChildren(item.path)
            var localFreed: Int64 = 0
            for child in children {
                let childSize = DiskUtils.folderSize(child)
                do {
                    try Trash.delete(child, mode: mode)
                    localFreed += childSize
                } catch {
                    Logger.shared.log(.error, "Failed to delete \(child): \(error.localizedDescription)")
                }
            }
            freed += localFreed
            Logger.shared.log(.action, "Cleaned \(item.label ?? item.path) [\(DiskUtils.formatBytes(localFreed))/\(DiskUtils.formatBytes(before))]")
        }
        return freed
    }
}
