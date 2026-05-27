import Foundation

struct HomebrewScanner: Scanner {
    let id = "homebrew"
    let displayName = "Homebrew cache"

    func scan(config: AppConfig) -> CleanCategory? {
        guard let brew = Shell.which("brew") else { return nil }

        // Resolve $(brew --cache) once.
        let cacheResult = Shell.run(brew, args: ["--cache"])
        let cachePath = cacheResult.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cachePath.isEmpty else { return nil }

        let cacheSize = DiskUtils.folderSize(cachePath)
        // Also include Homebrew downloads cache
        var items: [CleanItem] = []
        if cacheSize > 0 {
            items.append(CleanItem(path: cachePath, sizeBytes: cacheSize, label: "brew --cache"))
        }

        let logs = DiskUtils.expandTilde("~/Library/Logs/Homebrew")
        let logsSize = DiskUtils.folderSize(logs)
        if logsSize > 0 {
            items.append(CleanItem(path: logs, sizeBytes: logsSize, label: "Homebrew logs"))
        }

        guard !items.isEmpty else { return nil }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Téléchargements de formules + anciens artefacts (regénérés à la prochaine install)",
            safetyReason: "Anciens téléchargements de bottles et symlinks orphelins, supprimés par `brew cleanup`. Les paquets installés ne sont pas touchés.",
            items: items,
            scannerToken: id
        )
    }

    func previewCommands(category: CleanCategory, mode: DeletionMode) -> [String] {
        if mode == .dryRun { return ["(dry-run) brew cleanup -s --prune=all"] }
        return ["brew cleanup -s --prune=all"]
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        guard let brew = Shell.which("brew") else { return 0 }
        progress("→ brew cleanup -s --prune=all")
        let before = category.totalBytes
        if mode == .dryRun {
            Logger.shared.log(.action, "Would run: brew cleanup -s --prune=all")
            return before
        }
        let res = Shell.run(brew, args: ["cleanup", "-s", "--prune=all"])
        if res.exitCode != 0 {
            Logger.shared.log(.warn, "brew cleanup exited \(res.exitCode): \(res.stderr.prefix(200))")
        }
        // Compute actual freed via rescan
        let cacheResult = Shell.run(brew, args: ["--cache"])
        let cachePath = cacheResult.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let after = DiskUtils.folderSize(cachePath) + DiskUtils.folderSize(DiskUtils.expandTilde("~/Library/Logs/Homebrew"))
        let freed = max(0, before - after)
        Logger.shared.log(.action, "Homebrew cleaned [\(DiskUtils.formatBytes(freed))]")
        return freed
    }
}
