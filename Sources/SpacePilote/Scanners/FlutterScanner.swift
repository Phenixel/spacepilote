import Foundation

struct FlutterScanner: Scanner {
    let id = "flutter"
    let displayName = "Flutter / Dart caches"

    private let targets: [(String, String, Safety)] = [
        ("~/.pub-cache", "pub-cache", .aggressive),
        ("~/.dart", ".dart", .safe),
        ("~/.flutter", ".flutter", .safe),
        ("~/.dartServer", ".dartServer", .safe)
    ]

    func scan(config: AppConfig) -> CleanCategory? {
        var items: [CleanItem] = []
        var hasAggressive = false
        for (path, label, safety) in targets {
            let expanded = DiskUtils.expandTilde(path)
            let size = DiskUtils.folderSize(expanded)
            if size > 0 {
                items.append(CleanItem(path: expanded, sizeBytes: size, label: label))
                if safety == .aggressive { hasAggressive = true }
            }
        }
        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: hasAggressive ? .aggressive : .safe,
            description: "pub-cache (re-téléchargeable), .dart, .flutter",
            safetyReason: "Le pub-cache sera re-téléchargé au prochain `flutter pub get` (peut prendre plusieurs minutes selon la connexion et la taille des dépendances). Les caches .dart/.flutter sont automatiques.",
            items: items,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        var freed: Int64 = 0
        for item in category.items {
            progress("→ \(item.label ?? item.path)")
            let before = item.sizeBytes
            let children = DiskUtils.listChildren(item.path)
            var local: Int64 = 0
            for child in children {
                let s = DiskUtils.folderSize(child)
                do {
                    try Trash.delete(child, mode: mode)
                    local += s
                } catch {
                    Logger.shared.log(.error, "Failed: \(child) — \(error.localizedDescription)")
                }
            }
            freed += local
            Logger.shared.log(.action, "Cleaned \(item.label ?? item.path) [\(DiskUtils.formatBytes(local))/\(DiskUtils.formatBytes(before))]")
        }
        return freed
    }
}
