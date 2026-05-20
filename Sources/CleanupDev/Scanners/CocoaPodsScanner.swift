import Foundation

struct CocoaPodsScanner: Scanner {
    let id = "cocoapods"
    let displayName = "CocoaPods repos"

    func scan(config: AppConfig) -> CleanCategory? {
        let repos = DiskUtils.expandTilde("~/.cocoapods/repos")
        let cache = DiskUtils.expandTilde("~/Library/Caches/CocoaPods")
        var items: [CleanItem] = []
        let reposSize = DiskUtils.folderSize(repos)
        if reposSize > 0 { items.append(CleanItem(path: repos, sizeBytes: reposSize, label: "repos")) }
        let cacheSize = DiskUtils.folderSize(cache)
        if cacheSize > 0 { items.append(CleanItem(path: cache, sizeBytes: cacheSize, label: "Library/Caches/CocoaPods")) }
        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .aggressive,
            description: "Repos clonés (regénérables via `pod setup`) et caches",
            safetyReason: "Les repos seront re-clonés via `pod setup` ou `pod install` (5-10 minutes pour le specs repo principal).",
            items: items,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
