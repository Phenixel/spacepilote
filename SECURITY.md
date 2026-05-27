# Politique de sécurité

`spacepilote` supprime des fichiers sur le système de l'utilisateur. Une faille
ici peut détruire des données. On prend le sujet au sérieux.

## Signaler une vulnérabilité

**Ne pas** ouvrir d'Issue publique pour une faille qui pourrait être exploitée
ou qui pourrait détruire des données utilisateur (ex : un scanner qui
supprime un chemin protégé, contournement de `neverDelete`, bug `--hard`,
échappement de caractères dans une commande shell, etc.).

Utilise à la place le canal privé GitHub :

1. Va sur https://github.com/Phenixel/spacepilote/security/advisories
2. Clique sur **"Report a vulnerability"**
3. Décris le scénario reproductible, la version touchée, l'impact estimé

Un advisory privé permet de discuter et de patcher avant que le détail soit
public.

## Versions supportées

Seule la branche `main` est patchée. Le projet est en pré-1.0 — pas de
maintien de branches release.

## Périmètre

Sont considérés comme failles de sécurité :

- Suppression de fichiers en dehors du périmètre annoncé d'un scanner
- Contournement de `neverDelete` / `exclude` de la config
- Bug `requiresExplicitConfirmation` qui sauterait la confirmation
- Injection shell via un chemin contrôlé par l'utilisateur (nom de fichier,
  config) dans une commande `Shell.run(...)` ou un `previewCommands(...)`
- Élévation de privilèges (le binaire ne devrait jamais demander sudo)

Ne sont **pas** des failles :

- Le mode `--hard --yes` qui supprime sans confirmation (c'est le contrat
  documenté)
- La suppression de caches qui doivent être re-téléchargés (c'est le but)
- Le rapport `~/Desktop/spacepilote_rapport_*.txt` (info publique sur la
  machine locale uniquement)

## Réponse

J'essaie d'accuser réception sous 7 jours et de patcher sous 30 jours selon
la gravité. C'est un projet maintenu en marge — si tu as besoin d'une
réponse plus rapide pour un déploiement critique, dis-le dans l'advisory.
