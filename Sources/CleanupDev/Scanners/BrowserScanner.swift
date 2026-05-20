import Foundation

struct BrowserScanner: Scanner {
    let id = "browsers"
    let displayName = "Navigateurs (caches)"

    /// Each tuple: (cache subpath relative to home, display label)
    private let targets: [(String, String)] = [
        ("Library/Caches/com.apple.Safari", "Safari Caches"),
        ("Library/Safari/LocalStorage", "Safari LocalStorage"),

        ("Library/Caches/Google/Chrome", "Chrome Caches"),
        ("Library/Application Support/Google/Chrome/Default/Service Worker/CacheStorage", "Chrome ServiceWorker"),
        ("Library/Application Support/Google/Chrome/Default/Cache", "Chrome HTTP Cache"),
        ("Library/Application Support/Google/Chrome/Default/Code Cache", "Chrome Code Cache"),
        ("Library/Application Support/Google/Chrome/Default/GPUCache", "Chrome GPU Cache"),

        ("Library/Caches/Firefox", "Firefox Caches"),
        // Firefox profiles live under random subdir names — handled below via wildcard.

        ("Library/Caches/BraveSoftware/Brave-Browser", "Brave Caches"),
        ("Library/Application Support/BraveSoftware/Brave-Browser/Default/Cache", "Brave HTTP Cache"),
        ("Library/Application Support/BraveSoftware/Brave-Browser/Default/Code Cache", "Brave Code Cache"),

        ("Library/Caches/Microsoft Edge", "Edge Caches"),
        ("Library/Application Support/Microsoft Edge/Default/Cache", "Edge HTTP Cache"),

        ("Library/Caches/Company.thebrowser.Browser", "Arc Caches"),
    ]

    func scan(config: AppConfig) -> CleanCategory? {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        var items: [CleanItem] = []

        for (sub, label) in targets {
            let path = (home as NSString).appendingPathComponent(sub)
            let size = DiskUtils.folderSize(path)
            if size > 0 {
                items.append(CleanItem(path: path, sizeBytes: size, label: label))
            }
        }

        // Firefox profile caches (cache2/ under random profile names)
        let firefoxProfiles = (home as NSString).appendingPathComponent("Library/Application Support/Firefox/Profiles")
        for profile in DiskUtils.listChildren(firefoxProfiles) {
            let cache2 = (profile as NSString).appendingPathComponent("cache2")
            let size = DiskUtils.folderSize(cache2)
            if size > 0 {
                let profileName = (profile as NSString).lastPathComponent
                items.append(CleanItem(path: cache2, sizeBytes: size, label: "Firefox cache2 (\(profileName))"))
            }
        }

        guard !items.isEmpty else { return nil }
        items.sort { $0.sizeBytes > $1.sizeBytes }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Caches HTTP, code et GPU de Safari/Chrome/Firefox/Brave/Edge/Arc",
            safetyReason: "Les caches navigateur sont re-téléchargés à la navigation (chargement légèrement plus lent au premier accès à chaque site). Aucun impact sur tes favoris, historique, mots de passe ou extensions.",
            items: items,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
