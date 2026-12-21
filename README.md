> Créé par Aurélien Moote - Moo - 2026. Logiciel libre (licence MIT) :
> réutilisable à condition de conserver la mention de l'auteur.

# Handoff System

Passe d'un assistant IA à l'autre sans perdre le contexte : Claude Code, Codex, Gemini CLI, et les assistants web (ChatGPT, Claude.ai, Gemini…).

Un seul fichier, `CONTEXT.md` à la racine du projet, sert de passation. Les assistants en ligne de commande le **chargent tout seuls** au démarrage et le **mettent à jour tout seuls** quand du travail a été fait. Pour les assistants web, une commande copie le contexte dans le presse-papiers et une autre récupère la réponse.

```
Claude Code ──┐                          ┌── ChatGPT / Claude.ai / Gemini web
Codex ────────┼──  CONTEXT.md (+ git)  ──┤     handoff export  →  coller
Gemini CLI ───┘   chargé et mis à jour   └──   handoff import  ←  copier la réponse
                  automatiquement
```

---

## Installation

Il faut `bash` et `git`, plus `node` ou `python3` pour écrire les réglages des hooks.

```bash
git clone --depth 1 https://github.com/auremoo/handoff-system
cd handoff-system
./install.sh                 # pour tous tes projets (recommandé)
```

Ou sans cloner :

```bash
curl -fsSL https://raw.githubusercontent.com/auremoo/handoff-system/main/install.sh | bash
```

Variantes :

| Commande | Effet |
|---|---|
| `./install.sh --project [dossier]` | Seulement ce projet (ajoute aussi un bloc de consignes dans `AGENTS.md` pour Cursor, Copilot…) |
| `./install.sh --tools claude,codex` | Seulement certains outils (`claude`, `codex`, `gemini`) |
| `./install.sh --no-hooks` | Sans automatisme : skills et consignes seulement |
| `./install.sh --uninstall [--project …]` | Retire tout. Les `CONTEXT.md` ne sont jamais touchés |

L'installation est idempotente (tu peux la relancer pour mettre à jour) et ne modifie que ses propres entrées : tes réglages et hooks existants sont conservés. L'ancienne version (`.claude/commands/handoff.md`) est retirée automatiquement.

**Codex** : les hooks doivent être approuvés une fois avec `/hooks` dans le CLI.

---

## Utilisation

### Entre assistants en ligne de commande

Rien à faire dans le cas courant :

1. Tu travailles dans Claude Code. Après 45 min de travail effectif (des fichiers ont changé), il met `CONTEXT.md` à jour de lui-même en fin de tour.
2. Tu ouvres Codex ou Gemini CLI dans le même projet : `CONTEXT.md` est injecté au démarrage, avec la dérive git depuis la passation (branche changée, commits, fichiers modifiés). L'assistant propose de reprendre à la « Prochaine action immédiate ».

Pour forcer une passation, avec éventuellement des précisions :

| Outil | Écrire `CONTEXT.md` | Recharger |
|---|---|---|
| Claude Code | `/handoff le cache n'est pas résolu, abandonner Redis` | `/init-context` |
| Codex | `$handoff …` | `$init-context` |
| Gemini CLI | `/handoff …` | `/init-context` |
| N'importe lequel | « fais un handoff » | « reprends depuis CONTEXT.md » |

Astuce Claude Code : `/handoff` puis `/clear` repart d'un contexte propre avec la passation rechargée automatiquement.

### Avec un assistant web (ChatGPT, Claude.ai, Gemini…)

```bash
handoff export src/api.ts src/cache.ts   # contexte + état git + fichiers → presse-papiers
```

Colle le tout comme premier message. Le texte contient déjà les consignes de reprise et demande à l'assistant de renvoyer un `CONTEXT.md` complet quand tu lui diras « handoff ».

Au retour, copie sa réponse (le texte autour du bloc est ignoré) puis :

```bash
handoff import            # lit le presse-papiers ; ou : handoff import reponse.md
```

L'ancienne version est sauvegardée. La prochaine session CLI charge la nouvelle.

### Voir où on en est

```bash
handoff status
```

---

## Ce qui est installé

| | Claude Code | Codex | Gemini CLI |
|---|---|---|---|
| Skills `handoff` et `init-context` | `~/.claude/skills/` | `~/.agents/skills/` | `~/.agents/skills/` |
| Commandes | `/handoff`, `/init-context` | `$handoff`, `$init-context` | `/handoff`, `/init-context` (`~/.gemini/commands/`) |
| Chargement auto au démarrage | hook `SessionStart` | hook `SessionStart` | hook `SessionStart` |
| Passation auto en fin de tour | hook `Stop` | hook `Stop` | — (voir limites) |
| Réglages modifiés | `~/.claude/settings.json` | `~/.codex/hooks.json` | `~/.gemini/settings.json` |

Le script lui-même est copié dans `~/.handoff-system/bin/handoff`, avec un raccourci `~/.local/bin/handoff`.

En mode `--project`, les mêmes fichiers vont dans le projet (`.claude/`, `.agents/`, `.codex/`, `.gemini/`), les hooks Claude dans `.claude/settings.local.json` (non versionné), et un bloc de consignes est ajouté à `AGENTS.md` pour les outils sans hooks.

## Réglages

Variables d'environnement, ou lignes `CLÉ=valeur` dans `.handoff.conf` (projet) ou `~/.config/handoff-system/config` :

| Clé | Défaut | Rôle |
|---|---|---|
| `HANDOFF_AUTO` | `on` | Passation automatique en fin de tour (`off` pour la couper) |
| `HANDOFF_AUTO_MINUTES` | `45` | Délai minimal : pas avant 45 min de session, ni plus d'une fois par 45 min, et seulement si le dépôt a changé |
| `HANDOFF_FILE` | `CONTEXT.md` | Nom du fichier de passation |

## Ce que contient CONTEXT.md

| Section | Contenu |
|---|---|
| Ligne `handoff-meta` | Branche, commit, date, outil : sert à détecter la dérive |
| TL;DR + consignes de reprise | État actuel en 1 phrase, règles pour l'assistant suivant |
| Stack / branche | Tirés de la session et de git |
| Objectif de la session | 1-2 phrases |
| Ce qui a été fait | Tâches terminées |
| Tâche en cours | Fichier exact + étape où on s'est arrêté |
| Prochaine action | Une seule action concrète |
| Décisions prises | Choix d'archi, libs, patterns — conservés d'une passation à l'autre |
| Fichiers non commités, derniers commits | `git status`, `git log` |
| Pièges à éviter | Ce que l'assistant suivant ne doit pas faire — conservés aussi |

`CONTEXT.md` contient du contexte local : ajoute-le à `.gitignore` si tu ne veux pas le versionner. Le versionner permet au contraire de reprendre sur une autre machine.

## Limites connues

- **Passation auto** : seulement dans Claude Code et Codex. Le hook équivalent de Gemini CLI (`AfterAgent`) rejette la réponse en cours pour forcer une relance, ce qui serait trop intrusif. Dans Gemini, la passation se fait sur demande.
- **Projets sans git** : le chargement fonctionne, mais pas la passation automatique ni la détection de dérive (elles reposent sur l'état du dépôt).
- **Windows** : il faut Git Bash (les hooks lancent `bash`). Les chemins sont convertis au format `C:/…`. Testé sous Linux uniquement à ce jour.
- **Assistants web** : la passation reste un copier-coller, aucun assistant web ne peut écrire dans ton projet. Une alternative est de brancher le même serveur MCP (mémoire ou fichiers) sur les deux.
- Le chargement auto ajoute le contenu de `CONTEXT.md` au contexte de chaque session : garde-le dense.

## Tests

```bash
./tests/run.sh      # nécessite jq ; installe dans un HOME temporaire, ne touche pas au tien
```

---

## Auteur & licence

Créé par **Aurélien Moote - Moo - 2026**.
Distribué sous licence [MIT](LICENSE) — réutilisable à condition de conserver la mention de l'auteur.
