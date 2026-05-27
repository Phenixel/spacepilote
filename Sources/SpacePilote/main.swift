import Foundation
import ArgumentParser

struct SpacePilote: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "spacepilote",
        abstract: "Analyser et nettoyer les caches de développement Flutter/Android/iOS sur macOS",
        version: "0.1.0",
        subcommands: [ScanCommand.self, CleanCommand.self, WatchCommand.self, TUICommand.self],
        defaultSubcommand: TUICommand.self
    )

    static let usageExamples: String = """

    EXEMPLES
      spacepilote                     # interface TUI interactive
      spacepilote scan                # rapport texte plat
      spacepilote scan --json         # rapport JSON pour pipelines
      spacepilote clean               # interactif catégorie par catégorie
      spacepilote clean --yes         # tout valider sans demander
      spacepilote clean --dry-run     # simuler
      spacepilote clean --hard --yes  # rm -rf direct (irréversible)
      spacepilote clean --safe-only   # uniquement catégories safe
      spacepilote watch               # surveillance continue

    CONFIG
      Fichier ~/.spacepilote.json créé automatiquement au 1er lancement.

    RAPPORT
      Chaque exécution écrit ~/Desktop/spacepilote_rapport_<date>.txt
    """
}

SpacePilote.main()
