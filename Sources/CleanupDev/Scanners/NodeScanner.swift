import Foundation

struct NodeScanner: Scanner {
    let id = "node"
    let displayName = "Node.js caches & node_modules"

    func scan(config: AppConfig) -> CleanCategory? {
        var items: [CleanItem] = []

        for sub in ["~/.npm/_cacache", "~/.yarn/cache", "~/.pnpm-store", "~/Library/Caches/Yarn"] {
            let path = DiskUtils.expandTilde(sub)
            let size = DiskUtils.folderSize(path)
            if size > 0 {
                items.append(CleanItem(path: path, sizeBytes: size, label: sub))
            }
        }

        let projects = ProjectDetector.findProjects(
            in: config.projectSearchPaths,
            maxDepth: config.projectSearchMaxDepth,
            exclude: config.exclude
        )
        for project in projects {
            if let nm = project.nodeModulesPath {
                let size = DiskUtils.folderSize(nm)
                if size > 0 {
                    let label = "node_modules @ " + ((project.rootPath as NSString).lastPathComponent)
                    items.append(CleanItem(path: nm, sizeBytes: size, label: label))
                }
            }
            for build in project.buildDirs {
                let size = DiskUtils.folderSize(build)
                if size > 0 {
                    let label = ((build as NSString).lastPathComponent) + " @ " + ((project.rootPath as NSString).lastPathComponent)
                    items.append(CleanItem(path: build, sizeBytes: size, label: label))
                }
            }
        }

        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .aggressive,
            description: "npm/yarn/pnpm caches + node_modules et dossiers build des projets détectés",
            safetyReason: "Chaque projet nécessitera un `npm install` ou `yarn install` (1-5 min/projet selon les dépendances). Les caches npm/yarn seront re-remplis automatiquement.",
            items: items,
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        defaultClean(category: category, mode: mode, progress: progress)
    }
}
