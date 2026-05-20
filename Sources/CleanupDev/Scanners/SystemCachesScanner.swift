import Foundation

/// Generic ~/Library/Caches/* and ~/Library/Logs/* sweep, minus paths already
/// covered by dedicated scanners (Xcode, JetBrains, Yarn, etc.).
struct SystemCachesScanner: Scanner {
    let id = "system-caches"
    let displayName = "Caches macOS (apps)"

    private let coveredBundleNames: Set<String> = [
        // already handled elsewhere
        "com.apple.dt.Xcode", "JetBrains", "Yarn", "CocoaPods",
        "com.apple.Safari", "Google", "Firefox", "Company.thebrowser.Browser",
        "BraveSoftware", "Microsoft Edge"
    ]

    private let minSize: Int64 = 10 * 1024 * 1024  // 10 MB

    func scan(config: AppConfig) -> CleanCategory? {
        let caches = DiskUtils.expandTilde("~/Library/Caches")
        let logs = DiskUtils.expandTilde("~/Library/Logs")
        var items: [CleanItem] = []

        for parent in [caches, logs] {
            for child in DiskUtils.listChildren(parent) {
                let name = (child as NSString).lastPathComponent
                if coveredBundleNames.contains(name) { continue }
                let size = DiskUtils.folderSize(child)
                if size >= minSize {
                    let parentLabel = (parent as NSString).lastPathComponent
                    items.append(CleanItem(path: child, sizeBytes: size, label: "\(parentLabel)/\(name)"))
                }
            }
        }

        // Diagnostic reports
        let dr = DiskUtils.expandTilde("~/Library/Logs/DiagnosticReports")
        let drSize = DiskUtils.folderSize(dr)
        if drSize >= minSize {
            items.append(CleanItem(path: dr, sizeBytes: drSize, label: "DiagnosticReports (rapports de crash)"))
        }

        items.sort { $0.sizeBytes > $1.sizeBytes }
        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Caches et logs d'applications macOS (re-créés à l'usage)",
            safetyReason: "Caches d'applications tierces (Spotify, Slack, etc.) regénérés à l'usage normal. Les logs de diagnostic sont des rapports de crash anciens, sans impact fonctionnel.",
            items: items,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
