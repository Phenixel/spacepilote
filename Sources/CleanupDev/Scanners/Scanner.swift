import Foundation

protocol Scanner {
    var id: String { get }
    var displayName: String { get }
    func scan(config: AppConfig) -> CleanCategory?
    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64
}

extension Scanner {
    /// Default cleaner: delete every item path. Returns total bytes deleted.
    func defaultClean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        var freed: Int64 = 0
        for item in category.items {
            progress("→ \(item.path)")
            let before = item.sizeBytes
            do {
                try Trash.delete(item.path, mode: mode)
                freed += before
                Logger.shared.log(.action, "Deleted (\(modeLabel(mode))): \(item.path) [\(DiskUtils.formatBytes(before))]")
            } catch {
                Logger.shared.log(.error, "Failed to delete \(item.path): \(error.localizedDescription)")
            }
        }
        return freed
    }

    private func modeLabel(_ mode: DeletionMode) -> String {
        switch mode {
        case .trash: return "trash"
        case .hard: return "hard"
        case .dryRun: return "dry-run"
        }
    }
}

enum ScannerRegistry {
    static func all(config: AppConfig) -> [Scanner] {
        [
            // Dev caches
            XcodeScanner(),
            SimulatorScanner(),
            FlutterScanner(),
            CocoaPodsScanner(),
            AndroidScanner(),
            JetBrainsScanner(),
            NodeScanner(),
            DockerScanner(),
            DaVinciScanner(),
            // System caches (clean-my-mac scope)
            SystemCachesScanner(),
            BrowserScanner(),
            HomebrewScanner(),
            iOSBackupScanner(),
            MailMessagesScanner(),
            OldDownloadsScanner(),
            // Native macOS mechanisms
            TimeMachineScanner(),
            TrashScanner()
        ]
    }
}
