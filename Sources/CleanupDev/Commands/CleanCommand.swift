import Foundation
import ArgumentParser

struct CleanCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "clean",
        abstract: "Nettoyer les caches après confirmation"
    )

    @Flag(name: .long, help: "Tout valider sans demander")
    var yes: Bool = false

    @Flag(name: .long, help: "Simuler sans rien supprimer")
    var dryRun: Bool = false

    @Flag(name: .long, help: "rm -rf direct (saute la Corbeille)")
    var hard: Bool = false

    @Flag(name: .long, help: "Ne traiter que les catégories 'safe'")
    var safeOnly: Bool = false

    func run() throws {
        let mode: DeletionMode = dryRun ? .dryRun : (hard ? .hard : .trash)
        let config = AppConfig.loadOrCreate()
        let scanners = ScannerRegistry.all(config: config)
        let scannerMap = Dictionary(uniqueKeysWithValues: scanners.map { ($0.id, $0) })

        Logger.shared.section("Clean (mode: \(modeDescription(mode)))")
        print(ANSI.paint("→ Scan en cours...", .dim))
        let report = runScan(scanners: scanners, config: config, showProgress: true)

        var candidates = report.sortedBySize
        if safeOnly {
            candidates = candidates.filter { $0.safety == .safe }
        }

        guard !candidates.isEmpty else {
            print(ANSI.paint("Rien à nettoyer.", .green))
            return
        }

        var totalFreed: Int64 = 0

        for category in candidates {
            print()
            print(ANSI.paint(category.name, .bold) + ANSI.paint("  (\(DiskUtils.formatBytes(category.totalBytes)), \(category.safety.label))", .dim))
            print(ANSI.paint("  \(category.description)", .dim))
            let reasonColor: ANSI.Color = category.safety == .safe ? .gray : .yellow
            print(ANSI.paint("  Pourquoi : \(category.safetyReason)", reasonColor))
            for item in category.items.prefix(5) {
                let label = item.label ?? item.path
                print(ANSI.paint("    • \(label) — \(DiskUtils.formatBytes(item.sizeBytes))", .gray))
            }
            if category.items.count > 5 {
                print(ANSI.paint("    … (\(category.items.count - 5) entrées de plus)", .gray))
            }

            // Show commands that will run
            if let scanner = scannerMap[category.scannerToken] {
                let commands = scanner.previewCommands(category: category, mode: mode)
                if !commands.isEmpty {
                    print(ANSI.paint("  Commandes :", .dim, .bold))
                    for cmd in commands.prefix(5) {
                        print(ANSI.paint("    → \(cmd)", .cyan))
                    }
                    if commands.count > 5 {
                        print(ANSI.paint("    … (\(commands.count - 5) commandes de plus)", .dim))
                    }
                }
            }

            let shouldClean: Bool
            if yes {
                if category.requiresExplicitConfirmation {
                    print(ANSI.paint("  Confirmation explicite requise même avec --yes — saisis 'yes' :", .yellow), terminator: " ")
                    let answer = readLine() ?? ""
                    shouldClean = (answer.lowercased() == "yes")
                } else {
                    shouldClean = true
                }
            } else {
                print(ANSI.paint("  Nettoyer ? [y/N] ", .yellow), terminator: "")
                let answer = readLine() ?? ""
                shouldClean = answer.lowercased().hasPrefix("y")
            }

            if !shouldClean {
                print(ANSI.paint("  ↳ skipped", .dim))
                continue
            }

            let freed = scannerMap[category.scannerToken]?.clean(category: category, mode: mode) { msg in
                print(ANSI.paint("    \(msg)", .dim))
            } ?? 0
            totalFreed += freed
            print(ANSI.paint("  ↳ libéré \(DiskUtils.formatBytes(freed))", .green))
        }

        print()
        print(String(repeating: "─", count: 60))
        let label = mode == .dryRun ? "Aurait libéré" : "Total libéré"
        print("\(label) : \(ANSI.paint(DiskUtils.formatBytes(totalFreed), .bold, .green))")
        print("Analysé      : \(DiskUtils.formatBytes(report.totalScanned))")

        Logger.shared.summary(scannedBytes: report.totalScanned, freedBytes: totalFreed)
        let url = Logger.shared.flush()
        print(ANSI.paint("Rapport : \(url.path)", .dim))
    }

    private func modeDescription(_ mode: DeletionMode) -> String {
        switch mode {
        case .trash: return "Corbeille (récupérable)"
        case .hard: return "rm -rf (irréversible)"
        case .dryRun: return "dry-run (simulation)"
        }
    }
}
