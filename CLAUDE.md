# spacepilote

CLI macOS qui scanne et nettoie les caches de développement (Flutter, Android, iOS,
Node, Docker, JetBrains, etc.) ainsi qu'un ensemble de caches système au-delà du dev
(navigateurs, ~/Library/Caches/*, Homebrew, iOS backups, Mail/Messages, vieux
téléchargements, Time Machine, Corbeille). Le binaire propose deux modes : un TUI
interactif plein écran (par défaut, avec une vue camembert via la touche `p`) et un
mode CLI scriptable pour automation. La touche `p` (TUI) ou `--chart` (mode plat)
affiche un donut chart ASCII de la répartition par catégorie.

## Stack

- **Langage** : Swift 5.9+ via Swift Package Manager
- **Plateforme cible** : macOS 13+
- **Dépendance unique** : `apple/swift-argument-parser`
- **Aucune dépendance ncurses / SwiftTUI** : le TUI est rendu à la main via codes
  ANSI + raw mode sur STDIN (`tcsetattr`)

## Commandes courantes

```bash
swift build                          # build debug
swift build -c release               # build release → .build/release/spacepilote
swift test                           # run tests
swift run spacepilote scan           # quick run via SPM
.build/release/spacepilote           # lance le TUI
.build/release/spacepilote scan      # rapport plat
.build/release/spacepilote clean --dry-run --yes
```

## Architecture

```
Sources/SpacePilote/
├── main.swift              # SpacePilote root command, route vers subcommands
├── Commands/               # ScanCommand, CleanCommand, TUICommand, WatchCommand
├── Scanners/               # un fichier par catégorie ; tous conforment au protocole Scanner
├── TUI/                    # rendering ANSI : RawMode, KeyReader, Screen, BarRenderer, PieChart
├── Core/                   # Shell, DiskUtils, ANSI, Trash, Logger, Config, ProjectDetector
└── Models/                 # Safety (enum), CleanCategory, ScanReport

Tests/SpacePiloteTests/
├── DiskUtilsTests.swift        # formatBytes, expandTilde, folderSize via du
├── ProjectDetectorTests.swift  # marker detection, depth, exclude, noise skipping
├── BarRendererTests.swift      # bar + ProgressBar edge cases (zero/full/overflow)
├── PieChartTests.swift         # slice grouping, empty/zero rendering
├── ConfigTests.swift           # Codable roundtrip, totals
└── ShellTests.swift            # echo, which, missing binary
```

Le **protocole `Scanner`** (Sources/SpacePilote/Scanners/Scanner.swift) est le point
d'extension principal. Chaque scanner :

1. Implémente `scan(config:) -> CleanCategory?` : retourne `nil` si aucun cache trouvé,
   sinon une `CleanCategory` avec ses `items` (chemins + tailles).
2. Implémente `clean(category:mode:progress:) -> Int64` : nettoie selon le mode
   (`.trash`, `.hard`, `.dryRun`) et retourne le nombre d'octets effectivement libérés.
3. Est enregistré dans `ScannerRegistry.all(config:)` pour apparaître dans le scan.

Les scanners qui se contentent de supprimer leurs `items` peuvent appeler
`defaultClean(category:mode:progress:)` fourni par l'extension du protocole.

## Calcul des tailles

`DiskUtils.folderSize(_:)` shell-out à `du -sk` plutôt qu'un walker `FileManager`
custom — `du` est nettement plus rapide sur des arbres de fichiers larges
(`node_modules`, `.gradle/caches`, etc.).

## Suppression : Corbeille vs hard

Par défaut, suppression via `FileManager.trashItem(at:resultingItemURL:)` —
les fichiers atterrissent dans `~/.Trash/` et restent récupérables. Le mode `--hard`
shortcut vers `FileManager.removeItem` pour libérer l'espace immédiatement.
`Time Machine local snapshots` et `Docker prune` ont leur propre mécanisme natif
et ne passent jamais par la Corbeille.

## TUI : raw mode et alt screen

`RawMode.enter()` désactive `ICANON` + `ECHO` + `ISIG` sur STDIN, ce qui permet de
lire les touches une à une (incluant les séquences arrow keys `\e[A/B/C/D`).
Le `defer { RawMode.exit() }` et un handler SIGINT garantissent que le terminal
revient en état normal même en cas de crash. L'alt screen
(`\e[?1049h` / `\e[?1049l`) isole le rendu du scrollback.

## Config utilisateur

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

`projectSearchPaths` sert au `NodeScanner` pour trouver les `node_modules` via
`ProjectDetector` (cherche `pubspec.yaml`, `package.json`, `build.gradle`).

## Rapport

Chaque exécution écrit `~/Desktop/spacepilote_rapport_YYYY-MM-DD_HH-MM-SS.txt`.
Le `Logger` (singleton) bufferise les lignes et flush à la fin.

## Ajouter un nouveau scanner

1. Créer `Sources/SpacePilote/Scanners/MyScanner.swift` conformant à `Scanner`
2. Implémenter `scan(config:)` qui retourne une `CleanCategory` ou `nil`
3. Choisir une `Safety` : `.safe` (caches re-générés automatiquement) ou
   `.aggressive` (caches dont la regénération est lente — pub-cache, gradle)
4. Implémenter `clean(...)` (ou appeler `defaultClean(...)`)
5. Ajouter une instance dans `ScannerRegistry.all(config:)`
6. Ajouter un test dans `Tests/SpacePiloteTests/` qui exerce `scan(config:)`
   sur un répertoire temporaire factice

## Tests

`swift test` exécute le target `SpacePiloteTests`. Les tests utilisent des
répertoires temporaires (`FileManager.default.temporaryDirectory`) pour ne pas
toucher au home réel. Pas de mocks — on shell-out à `du` et à `FileManager`
comme en prod.

## Scanners disponibles

**Caches dev** : Xcode, Simulators, Flutter/Dart (pub-cache, .dart, .flutter),
CocoaPods, Android/Gradle (caches, wrapper, AVD snapshots), JetBrains, Node
(npm/yarn/pnpm + node_modules détectés), Docker, DaVinci Resolve.

**Caches système (clean-my-mac scope)** : ~/Library/Caches/* (apps tierces),
navigateurs (Safari, Chrome, Firefox, Brave, Edge, Arc), Homebrew (`brew cleanup`),
iOS device backups (MobileSync), Mail Downloads + Messages Attachments, vieux
téléchargements (~/Downloads >90j, >5 MB).

**Mécanismes natifs macOS** : Time Machine local snapshots, Corbeille (vidage).

Pour ajouter un scanner, voir la section "Ajouter un nouveau scanner" et inscrire
l'instance dans `ScannerRegistry.all(config:)` (Scanner.swift).

## Sélection fine

Le TUI gère la sélection au niveau de l'item, pas seulement de la catégorie.
État interne : `itemSelection: [String: Set<Int>]` mappant un categoryId à
l'ensemble des indices d'items sélectionnés.

- Liste principale : `space` toggle la catégorie entière. La checkbox affiche
  `[ ]` (rien), `[~]` (partiel — la liste indique aussi "X/Y"), `[x]` (tout).
- Détail (`enter`) : `space` toggle item par item, `a` tout sélectionner /
  désélectionner, `i` inverser la sélection.
- Au moment du nettoyage, chaque `CleanCategory` est filtrée via
  `CleanCategory.filtered(by:)` pour ne passer que les items sélectionnés au
  scanner.

## Aperçu des commandes (preview)

Chaque scanner expose `previewCommands(category:mode:) -> [String]` (extension
par défaut sur le protocole `Scanner`). Override fait pour les scanners qui
délèguent à une commande shell unique : `DockerScanner` (`docker system prune`),
`SimulatorScanner` (`xcrun simctl delete unavailable`), `TimeMachineScanner`
(`tmutil deletelocalsnapshots <date>` par snapshot), `HomebrewScanner`
(`brew cleanup -s --prune=all`), `TrashScanner` (`osascript ... empty trash`).

L'écran de confirmation TUI et l'output de `spacepilote clean` affichent ces
commandes pour que l'utilisateur sache exactement ce qui va s'exécuter avant
de confirmer.

## Safety reasons

Chaque `CleanCategory` porte un champ `safetyReason: String` qui explique en
français le coût/risque de la suppression (re-téléchargement, ré-installation,
durée, perte potentielle de données utilisateur). Affiché dans l'écran de
confirmation TUI et dans `spacepilote clean`. Provided par chaque scanner —
defaults génériques si non fournis.

## Pie chart

`TUI/PieChart.swift` rend un donut chart ASCII via algorithme polaire (calcule
distance + angle pour chaque cellule, choisit la slice via boundaries cumulatives).
Top 6 catégories en couleurs distinctes, tail regroupé en "Autre". Aspect ratio
compensé (`aspect: 0.5`) car les cellules terminal sont ~2× plus hautes que larges.

## Sécurité : ce qui n'est JAMAIS supprimé

- Les AVD Android complets (seulement leurs snapshots)
- Les projets DaVinci Resolve (seulement les caches optimisés)
- Les iOS backups (rapportés mais confirmation explicite requise)
- Tout ce qui matche `neverDelete` dans la config
- Les chemins dans `exclude` ne sont pas explorés par `ProjectDetector`
