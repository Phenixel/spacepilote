import Foundation

struct AndroidScanner: Scanner {
    let id = "android"
    let displayName = "Android / Gradle"

    func scan(config: AppConfig) -> CleanCategory? {
        var items: [CleanItem] = []

        // Gradle caches
        for sub in ["~/.gradle/caches", "~/.gradle/wrapper/dists", "~/.gradle/daemon"] {
            let path = DiskUtils.expandTilde(sub)
            let size = DiskUtils.folderSize(path)
            if size > 0 {
                items.append(CleanItem(path: path, sizeBytes: size, label: sub))
            }
        }

        // Android SDK temp/intermediates
        for sub in [
            "~/Library/Android/sdk/.temp",
            "~/Library/Android/sdk/system-images",  // optional, but huge
            "~/Library/Android/sdk/.knownPackages"
        ] {
            let path = DiskUtils.expandTilde(sub)
            let size = DiskUtils.folderSize(path)
            if size > 0 {
                items.append(CleanItem(path: path, sizeBytes: size, label: sub))
            }
        }

        // AVD snapshots (only snapshot files, never the AVD itself)
        let avdRoot = DiskUtils.expandTilde("~/.android/avd")
        if FileManager.default.fileExists(atPath: avdRoot) {
            for avd in DiskUtils.listChildren(avdRoot) where avd.hasSuffix(".avd") {
                let snapshotDir = (avd as NSString).appendingPathComponent("snapshots")
                let size = DiskUtils.folderSize(snapshotDir)
                if size > 0 {
                    let name = (avd as NSString).lastPathComponent
                    items.append(CleanItem(path: snapshotDir, sizeBytes: size, label: "AVD snapshots: \(name)"))
                }
            }
        }

        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .aggressive,
            description: "Gradle caches/wrapper, SDK temp, AVD snapshots",
            items: items,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
