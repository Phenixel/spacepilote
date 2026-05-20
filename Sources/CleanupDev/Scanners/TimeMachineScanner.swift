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

        // One item per snapshot — path encodes the date for clean() to consume.
        let items = snapshots.map { date in
            CleanItem(path: date, sizeBytes: 0, label: "Snapshot \(prettifyDate(date))")
        }

        return CleanCategory(
            id: id,
            name: displayName,
            safety: .safe,
            description: "Snapshots locaux Time Machine (consomment de l'espace 'purgeable')",
            safetyReason: "Snapshots locaux APFS de Time Machine — recréés automatiquement à la prochaine sauvegarde Time Machine. Libère de l'espace 'purgeable' que macOS gère déjà tout seul, mais peut être utile si tu veux récupérer l'espace immédiatement.",
            items: items,
            scannerToken: id
        )
    }

    func previewCommands(category: CleanCategory, mode: DeletionMode) -> [String] {
        category.items.map { item in
            let prefix = mode == .dryRun ? "(dry-run) " : ""
            return "\(prefix)tmutil deletelocalsnapshots \(item.path)"
        }
    }

    func clean(category: CleanCategory, mode: DeletionMode, progress: (String) -> Void) -> Int64 {
        guard let tmutil = Shell.which("tmutil") else { return 0 }
        for item in category.items {
            let date = item.path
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
            if let range = line.range(of: #"\d{4}-\d{2}-\d{2}-\d{6}"#, options: .regularExpression) {
                dates.append(String(line[range]))
            }
        }
        return dates
    }

    private func prettifyDate(_ raw: String) -> String {
        // "2024-01-15-120000" → "2024-01-15 12:00"
        let comps = raw.split(separator: "-")
        guard comps.count == 4, comps[3].count >= 4 else { return raw }
        let time = comps[3]
        let hh = time.prefix(2)
        let mm = time.dropFirst(2).prefix(2)
        return "\(comps[0])-\(comps[1])-\(comps[2]) \(hh):\(mm)"
    }
}
