---
name: handoff
description: Écrit ou met à jour CONTEXT.md, le fichier de passation du projet, pour qu'un autre assistant IA (Claude, Codex, Gemini, ChatGPT…) ou une session future reprenne sans perdre le contexte. À utiliser quand l'utilisateur dit « handoff », « passation », « je passe sur un autre outil », « sauvegarde le contexte », quand le contexte approche de sa limite, ou quand un hook le demande.
argument-hint: "[précisions optionnelles]"
---
<!-- Handoff System — Auteur : Aurélien Moote - Moo - 2026 — Licence MIT -->

Écris `CONTEXT.md` à la racine du projet : une passation autonome pour un assistant qui n'aura pas notre historique.

Précisions de l'utilisateur, prioritaires : le texte qui accompagne la demande (`$ARGUMENTS` dans Claude Code). Peut être vide.

## Règles

- Ta source est cette conversation. N'explore pas le code et ne relis aucun fichier source : la passation est souvent lancée en limite de contexte.
- Une seule commande à lancer (saute-la si le projet n'est pas un dépôt git) :
  ```
  git rev-parse --abbrev-ref HEAD; git rev-parse --short HEAD; git status -sb; git log --oneline -5
  ```
- Stack : celle connue par la session ou par le fichier d'instructions du projet (`AGENTS.md`, `CLAUDE.md`, `GEMINI.md`). Ne regarde les fichiers racine (`package.json`, `pyproject.toml`, `Cargo.toml`, `go.mod`, `pom.xml`…) que si elle est inconnue.
- Si `CONTEXT.md` existe déjà : garde ses décisions et pièges encore valides, remplace tout le reste. S'il a été écrit par un autre assistant, conserve sa structure.
- Dense et précis : chemins exacts, noms de fonctions, messages d'erreur tels quels. N'invente rien. Une section sans contenu réel est omise (sauf TL;DR et Prochaine action).
- Si tu as été déclenché automatiquement (par un hook), ne pose aucune question et n'interromps pas le travail : écris le fichier, confirme en une ligne, puis reprends là où tu en étais si une tâche était en cours.

## Contenu de CONTEXT.md

La première ligne est une métadonnée lue par les scripts : remplis-la avec la branche et le commit obtenus ci-dessus (`-` hors dépôt git) et ton nom d'outil.

```
<!-- handoff-meta branch=[branche] commit=[hash court] date=[AAAA-MM-JJTHH:MM] by=[outil, ex. Claude Code / Codex / Gemini CLI] -->
# CONTEXT HANDOFF — [date et heure]

> **TL;DR** : [1 phrase — état actuel + prochaine action]
>
> **Pour l'assistant qui reprend** : commence directement par la « Prochaine action immédiate ». Ne redemande pas ce qui est déjà décidé ici. Si tu n'as pas accès à un fichier dont tu as besoin, demande-le. Sois concis. Avant de rendre la main, mets ce fichier à jour en gardant la même structure.

## Projet
- **Stack** : [stack]
- **Branche git** : [branche]

## Objectif de la session
[1-2 phrases]

## Ce qui a été fait ✅
[tâches terminées dans cette session]

## Tâche en cours ⚙️
**Fichier(s) concerné(s)** : [fichiers]
**Étape interrompue** : [description précise]

## Prochaine action immédiate 🎯
[UNE seule action concrète, la plus précise possible]

## Décisions importantes prises
[choix d'architecture, libs, patterns retenus — et pourquoi]

## Fichiers modifiés non commités
[sortie de git status : modifiés, indexés et nouveaux fichiers]

## Derniers commits
[git log --oneline -5]

## Contraintes / pièges à éviter ⚠️
[ce que l'assistant suivant NE doit PAS faire]
```

## Pour finir

Ne réaffiche pas le contenu du fichier. Réponds en deux lignes maximum : le fichier est écrit ; dans un autre assistant en ligne de commande il sera chargé automatiquement si le Handoff System y est installé, sinon il suffit de dire « lis CONTEXT.md et reprends » ; pour un assistant web, `handoff export` prépare le texte à coller.
