import Foundation
import ArgumentParser

struct CleanupDev: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "cleanup-dev",
        abstract: "Analyser et nettoyer les caches de développement Flutter/Android/iOS sur macOS",
        version: "0.1.0",
        subcommands: [ScanCommand.self, CleanCommand.self, WatchCommand.self, TUICommand.self],
        defaultSubcommand: TUICommand.self
    )

    static let usageExamples: String = """

    EXEMPLES
      cleanup-dev                     # interface TUI interactive
      cleanup-dev scan                # rapport texte plat
      cleanup-dev scan --json         # rapport JSON pour pipelines
      cleanup-dev clean               # interactif catégorie par catégorie
      cleanup-dev clean --yes         # tout valider sans demander
      cleanup-dev clean --dry-run     # simuler
      cleanup-dev clean --hard --yes  # rm -rf direct (irréversible)
      cleanup-dev clean --safe-only   # uniquement catégories safe
      cleanup-dev watch               # surveillance continue

    CONFIG
      Fichier ~/.cleanup-dev.json créé automatiquement au 1er lancement.

    RAPPORT
      Chaque exécution écrit ~/Desktop/cleanup_rapport_<date>.txt
    """
}

CleanupDev.main()
