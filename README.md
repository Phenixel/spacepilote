# spacepilote

CLI macOS qui scanne et nettoie les caches de développement (Flutter, Android,
iOS, Node, Docker, JetBrains, etc.) ainsi qu'un ensemble de caches système
au-delà du dev (navigateurs, `~/Library/Caches/*`, Homebrew, iOS backups,
Mail/Messages, vieux téléchargements, Time Machine, Corbeille).

Le binaire propose deux modes :

- **TUI interactif** (par défaut) : navigation au clavier, sélection fine par
  item, aperçu des commandes qui vont s'exécuter, vue camembert ASCII via `p`.
- **CLI scriptable** : `scan` / `clean` / `watch` pour automation.

## Installation

Prérequis : macOS 13+ et la toolchain Swift 5.9+ (livrée avec Xcode 15 ou
[swift.org](https://swift.org/install/macos/)).

```bash
git clone https://github.com/Phenixel/spacepilote.git
cd spacepilote
swift build -c release
cp .build/release/spacepilote /usr/local/bin/   # ou ~/bin, etc.
```

## Usage

```bash
spacepilote                      # interface TUI interactive (défaut)
spacepilote scan                 # rapport texte plat
spacepilote scan --json          # rapport JSON pour pipelines
spacepilote scan --chart         # ajoute un camembert ASCII
spacepilote clean                # interactif catégorie par catégorie
spacepilote clean --yes          # tout valider sans demander
spacepilote clean --dry-run      # simuler (ne supprime rien)
spacepilote clean --hard --yes   # rm -rf direct (irréversible)
spacepilote clean --safe-only    # uniquement catégories safe
spacepilote watch                # surveillance continue
```

### Raccourcis clavier (TUI)

| Touche       | Action                                              |
|--------------|-----------------------------------------------------|
| `↑` / `↓`    | Navigation                                          |
| `space`      | Toggle catégorie (ou item dans la vue détail)       |
| `enter`      | Ouvre la vue détail / valide la confirmation        |
| `a` / `i`    | (Détail) Tout sélectionner / inverser la sélection  |
| `p`          | Vue camembert                                       |
| `c`          | Lancer le nettoyage des éléments sélectionnés       |
| `q`          | Quitter                                             |

## Sécurité

- **Suppression par défaut via la Corbeille** (`FileManager.trashItem`) : les
  fichiers restent récupérables. `--hard` court-circuite vers `rm -rf` pour
  libérer l'espace immédiatement.
- **Aperçu des commandes** : avant chaque nettoyage, le TUI et `clean` affichent
  la liste exacte des commandes (`docker system prune`, `brew cleanup`,
  `tmutil deletelocalsnapshots`, etc.) qui vont s'exécuter.
- **Safety reasons** : chaque catégorie indique le coût d'une suppression
  (re-téléchargement, ré-installation, durée, perte potentielle).
- **Jamais supprimé** : AVD Android complets (seulement les snapshots), projets
  DaVinci Resolve (seulement les caches optimisés), iOS backups (rapportés
  mais confirmation explicite). Les chemins listés dans `neverDelete` /
  `exclude` (config) sont également protégés.

## Scanners disponibles

**Dev** : Xcode, Simulators, Flutter/Dart (pub-cache, .dart, .flutter),
CocoaPods, Android/Gradle (caches, wrapper, AVD snapshots), JetBrains, Node
(npm/yarn/pnpm + `node_modules` détectés), Docker, DaVinci Resolve.

**Système** : `~/Library/Caches/*`, navigateurs (Safari, Chrome, Firefox, Brave,
Edge, Arc), Homebrew (`brew cleanup`), iOS device backups (MobileSync), Mail
Downloads, Messages Attachments, vieux téléchargements (`~/Downloads` > 90 j,
> 5 MB), Time Machine local snapshots, Corbeille.

## Configuration

`~/.spacepilote.json` (créé au premier lancement) :

```json
{
  "projectSearchPaths": ["~/Documents", "~/Dev"],
  "projectSearchMaxDepth": 6,
  "watch": { "thresholdGB": 5.0, "intervalMinutes": 60 },
  "exclude": [],
  "neverDelete": []
}
```

`projectSearchPaths` sert au scanner Node pour trouver les `node_modules` via
détection de markers (`pubspec.yaml`, `package.json`, `build.gradle`).

## Rapport

Chaque exécution écrit `~/Desktop/spacepilote_rapport_<date>.txt`.

## Développement

```bash
swift build      # build debug
swift test       # 53 tests
swift run spacepilote scan
```

Voir [`CONTRIBUTING.md`](CONTRIBUTING.md) pour le workflow de contribution
(setup, style, comment ajouter un scanner, etc.) et [`CLAUDE.md`](CLAUDE.md)
pour le détail de l'architecture.

Pour signaler une faille de sécurité, voir [`SECURITY.md`](SECURITY.md).

## License

[PolyForm Noncommercial License 1.0.0](LICENSE) — usage non-commercial libre
(personnel, hobby, recherche, ONG, éducation, etc.). Tout usage commercial
nécessite une licence séparée : ouvre une Issue pour en discuter.

C'est une licence *source-available*, pas une licence OSS au sens OSI.
