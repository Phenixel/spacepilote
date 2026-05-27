# Contribuer à spacepilote

Merci de t'intéresser à spacepilote ! Voici comment contribuer efficacement.

## Setup

```bash
git clone https://github.com/Phenixel/spacepilote.git
cd spacepilote
swift build           # debug
swift test            # 53 tests, doivent tous passer
swift run spacepilote # lancer le TUI depuis SPM
```

Prérequis : macOS 13+, Swift 5.9+ (Xcode 15 ou toolchain swift.org).

## Workflow

1. Ouvre une **Issue** d'abord pour proposer une fonctionnalité non triviale
   ou signaler un bug — on cale ensemble l'approche avant le code.
2. Fork → branche dédiée (`feat/xxx` ou `fix/xxx`) → PR vers `main`.
3. Garde la PR ciblée : une intention par PR. Plutôt deux PRs petites
   qu'une grosse mêlée.
4. Tous les tests doivent passer (`swift test`).
5. Pour toute nouvelle catégorie ou règle de safety, **ajoute un test** qui
   exerce le scanner sur un répertoire temporaire factice.

## Style de code

- Swift 5.9, **pas de dépendance ajoutée** au-delà de
  `swift-argument-parser` sans discussion préalable.
- Aucune dépendance ncurses / SwiftTUI — le rendu se fait à la main via
  codes ANSI + raw mode sur STDIN. Si tu touches le TUI, garde cette
  contrainte.
- Pas de commentaires qui décrivent juste *ce que fait* le code. Réserve les
  commentaires aux invariants non évidents, contraintes cachées, workarounds.
- Identifiants nommés clairement, en anglais. Les strings utilisateur sont en
  français (mais commit messages en anglais).
- Évite l'over-engineering : pas d'abstraction prématurée, pas de feature
  flags pour des cas hypothétiques, pas de validation à des frontières
  internes.

## Ajouter un nouveau scanner

Un scanner = une catégorie de cache. Le flow :

1. Crée `Sources/SpacePilote/Scanners/MyScanner.swift` conformant à `Scanner`
   (`Sources/SpacePilote/Scanners/Scanner.swift`).
2. Implémente `scan(config:) -> CleanCategory?` : retourne `nil` si rien
   trouvé, sinon une `CleanCategory` avec ses `items` (chemins + tailles).
   Utilise `DiskUtils.folderSize(_:)` pour mesurer.
3. Choisis une `Safety` :
   - `.safe` — caches re-générés automatiquement à l'usage (ex : caches HTTP)
   - `.aggressive` — caches dont la regénération coûte (ex : `pub-cache`,
     `gradle`, dépendances à re-télécharger)
4. Fournis un `safetyReason` clair : explique en français le coût d'une
   suppression (re-téléchargement, durée, perte éventuelle de données).
5. Implémente `clean(category:mode:progress:) -> Int64` ou délègue à
   `defaultClean(...)` si tu te contentes de supprimer les `items`.
6. Si tu shell-out à une commande (`docker prune`, `tmutil`, etc.), override
   `previewCommands(category:mode:)` pour que l'utilisateur voie la commande
   exacte avant de confirmer.
7. Enregistre une instance dans `ScannerRegistry.all(config:)`
   (`Sources/SpacePilote/Scanners/Scanner.swift`).
8. Ajoute un test dans `Tests/SpacePiloteTests/` qui exerce `scan(config:)`
   sur un répertoire temporaire (`FileManager.default.temporaryDirectory`).

## Sécurité

Le projet supprime des fichiers — la barre est haute. Avant de merger un
scanner :

- Aucun chemin codé en dur qui pourrait dévorer des données utilisateur
  (`~/Documents/*`, `~/Desktop/*`, etc.).
- Toujours passer par `FileManager.trashItem(at:)` par défaut (la Corbeille
  est récupérable). Le mode `--hard` est explicite côté utilisateur.
- Respecter `neverDelete` et `exclude` de la config.
- Si la catégorie touche à des données potentiellement uniques (backups,
  projets), `requiresExplicitConfirmation: true` sur la `CleanCategory` et
  description du risque dans `safetyReason`.

Si tu trouves une faille (commande qui supprimerait des fichiers
utilisateur involontairement), voir [`SECURITY.md`](SECURITY.md).

## Commit messages

- Une ligne d'objet < 70 caractères, à l'impératif présent.
- Détail sur le **pourquoi** dans le corps, pas le **quoi** (le diff dit le
  quoi).
- Pas de scope/type prefix obligatoire — naturel suffit.

## Licence des contributions

En soumettant une PR, tu acceptes que ta contribution soit distribuée sous la
[PolyForm Noncommercial License 1.0.0](LICENSE) du projet.
