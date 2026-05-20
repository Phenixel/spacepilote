import Foundation

struct DockerScanner: Scanner {
    let id = "docker"
    let displayName = "Docker"

    func scan(config: AppConfig) -> CleanCategory? {
        // Report Docker.raw size if it exists, regardless of daemon status.
        let containerBase = DiskUtils.expandTilde("~/Library/Containers/com.docker.docker/Data")
        let baseSize = DiskUtils.folderSize(containerBase)

        guard let docker = Shell.which("docker") else {
            guard baseSize > 0 else { return nil }
            return CleanCategory(
                id: id,
                name: displayName,
                safety: .aggressive,
                description: "Docker CLI absent — taille reportée uniquement",
                safetyReason: "CLI Docker absent : impossible de prune proprement. Suppression manuelle non recommandée.",
                items: [CleanItem(path: containerBase, sizeBytes: baseSize, label: "Docker Data (CLI absent)")],
                requiresExplicitConfirmation: true,
                scannerToken: id
            )
        }

        let info = Shell.run(docker, args: ["info"])
        let daemonUp = info.exitCode == 0

        guard baseSize > 0 || daemonUp else { return nil }

        let item: CleanItem
        if daemonUp {
            item = CleanItem(path: containerBase, sizeBytes: baseSize, label: "Docker.raw (prunable via `docker system prune -f`)")
        } else {
            item = CleanItem(path: containerBase, sizeBytes: baseSize, label: "Docker Data (daemon arrêté, pas de prune)")
        }
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: daemonUp ? "docker system prune -a -f --volumes" : "Démarrer Docker Desktop pour pouvoir nettoyer",
            safetyReason: "Conteneurs/images supprimés seront re-pullés ou re-buildés selon les besoins. ⚠ Les volumes nommés non utilisés sont aussi supprimés.",
            items: [item],
            scannerToken: id
        )
    }

    func previewCommands(category: CleanCategory, mode: DeletionMode) -> [String] {
        if Shell.which("docker") == nil { return ["(docker CLI absent)"] }
        if mode == .dryRun { return ["(dry-run) docker system prune -a -f --volumes"] }
        return ["docker system prune -a -f --volumes"]
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        guard let docker = Shell.which("docker") else { return 0 }
        let info = Shell.run(docker, args: ["info"])
        guard info.exitCode == 0 else {
            Logger.shared.log(.warn, "Docker daemon down — skipping prune")
            return 0
        }
        progress("→ docker system prune -f")
        if mode == .dryRun {
            Logger.shared.log(.action, "Would run: docker system prune -f")
            return 0
        }
        let before = category.totalBytes
        let r = Shell.run(docker, args: ["system", "prune", "-a", "-f", "--volumes"])
        if r.exitCode != 0 {
            Logger.shared.log(.error, "docker prune failed: \(r.stderr)")
            return 0
        }
        let containerBase = DiskUtils.expandTilde("~/Library/Containers/com.docker.docker/Data")
        let after = DiskUtils.folderSize(containerBase)
        let freed = max(0, before - after)
        Logger.shared.log(.action, "Docker pruned [\(DiskUtils.formatBytes(freed))]")
        return freed
    }
}
