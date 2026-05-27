import Foundation

struct SimulatorScanner: Scanner {
    let id = "simulators"
    let displayName = "iOS Simulators"

    func scan(config: AppConfig) -> CleanCategory? {
        let devicesPath = DiskUtils.expandTilde("~/Library/Developer/CoreSimulator/Devices")
        let totalSize = DiskUtils.folderSize(devicesPath)
        guard totalSize > 0 else { return nil }

        guard let xcrun = Shell.which("xcrun") else {
            return CleanCategory(
                id: id,
                name: displayName,
                safety: .safe,
                description: "CoreSimulator/Devices (xcrun absent)",
                safetyReason: "xcrun absent — impossible de distinguer les simulateurs actifs des unavailable. Confirmation requise.",
                items: [CleanItem(path: devicesPath, sizeBytes: totalSize, label: "Devices")],
                requiresExplicitConfirmation: true,
                scannerToken: id
            )
        }

        // Try to estimate the unavailable subset by listing devices.
        let listResult = Shell.run(xcrun, args: ["simctl", "list", "devices", "unavailable"])
        let unavailableCount = listResult.stdout.split(separator: "\n").filter { $0.contains("unavailable") }.count

        var items: [CleanItem] = []
        if unavailableCount > 0 {
            // We can't easily get per-device sizes without scanning each — report aggregate.
            items.append(CleanItem(
                path: devicesPath,
                sizeBytes: totalSize,
                label: "Total CoreSimulator (\(unavailableCount) unavailable + actifs)"
            ))
        } else {
            items.append(CleanItem(path: devicesPath, sizeBytes: totalSize, label: "Total CoreSimulator (aucun unavailable)"))
        }

        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Supprime les simulateurs marqués 'unavailable' via `xcrun simctl delete unavailable`",
            safetyReason: "Ne supprime que les simulateurs marqués 'unavailable' par Xcode (versions iOS supprimées). Les simulateurs actifs ne sont jamais touchés.",
            items: items,
            scannerToken: id
        )
    }

    func previewCommands(category: CleanCategory, mode: DeletionMode) -> [String] {
        if mode == .dryRun { return ["(dry-run) xcrun simctl delete unavailable"] }
        return ["xcrun simctl delete unavailable"]
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        guard let xcrun = Shell.which("xcrun") else {
            Logger.shared.log(.error, "xcrun unavailable, cannot clean simulators")
            return 0
        }
        let devicesPath = DiskUtils.expandTilde("~/Library/Developer/CoreSimulator/Devices")
        let before = DiskUtils.folderSize(devicesPath)
        progress("→ xcrun simctl delete unavailable")

        if mode == .dryRun {
            Logger.shared.log(.action, "Would run: xcrun simctl delete unavailable")
            return 0
        }
        let res = Shell.run(xcrun, args: ["simctl", "delete", "unavailable"])
        if res.exitCode != 0 {
            Logger.shared.log(.error, "simctl delete unavailable failed: \(res.stderr)")
        }
        let after = DiskUtils.folderSize(devicesPath)
        let freed = max(0, before - after)
        Logger.shared.log(.action, "Simulators cleaned [\(DiskUtils.formatBytes(freed))]")
        return freed
    }
}
