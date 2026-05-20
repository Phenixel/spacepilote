import Foundation

struct TimeMachineScanner: Scanner {
    let id = "timemachine"
    let displayName = "Time Machine local snapshots"

    func scan(config: AppConfig) -> CleanCategory? {
        guard let tmutil = Shell.which("tmutil") else { return nil }
        let res = Shell.run(tmutil, args: ["listlocalsnapshots", "/"])
        guard res.exitCode == 0 else { return nil }

        let snapshots = parseSnapshots(res.stdout)
        guard !snapshots.isEmpty else { return nil }

        // No reliable per-snapshot size; report count.
        let item = CleanItem(
            path: "/",
            sizeBytes: 0,
            label: "\(snapshots.count) snapshot(s) local(aux) APFS"
        )
        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Snapshots locaux Time Machine (consomment de l'espace 'purgeable')",
            items: [item],
            scannerToken: id
        )
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        guard let tmutil = Shell.which("tmutil") else { return 0 }
        let res = Shell.run(tmutil, args: ["listlocalsnapshots", "/"])
        let snapshots = parseSnapshots(res.stdout)

        for date in snapshots {
            progress("→ tmutil deletelocalsnapshots \(date)")
            if mode == .dryRun {
                Logger.shared.log(.action, "Would delete snapshot \(date)")
                continue
            }
            let r = Shell.run(tmutil, args: ["deletelocalsnapshots", date])
            if r.exitCode != 0 {
                Logger.shared.log(.error, "tmutil delete \(date) failed: \(r.stderr)")
            } else {
                Logger.shared.log(.action, "Deleted snapshot \(date)")
            }
        }
        return 0  // sizes unknown
    }

    private func parseSnapshots(_ stdout: String) -> [String] {
        var dates: [String] = []
        for line in stdout.split(separator: "\n") {
            // line example: "com.apple.TimeMachine.2024-01-15-120000.local"
            if let range = line.range(of: #"\d{4}-\d{2}-\d{2}-\d{6}"#, options: .regularExpression) {
                dates.append(String(line[range]))
            }
        }
        return dates
    }
}
