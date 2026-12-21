---
name: init-context
description: Charge CONTEXT.md, le fichier de passation du projet, pour reprendre le travail d'une session précédente ou d'un autre assistant IA. À utiliser quand l'utilisateur dit « reprends », « où en était-on », « charge le contexte », ou au début d'une session si CONTEXT.md n'est pas déjà dans le contexte.
---
<!-- Handoff System — Auteur : Aurélien Moote - Moo - 2026 — Licence MIT -->

Si le contenu de `CONTEXT.md` est déjà dans ton contexte (injecté au démarrage de la session), ne le relis pas. Sinon, lis `CONTEXT.md` à la racine du projet. Ne lis rien d'autre et n'explore pas le code.

**S'il n'existe pas** : dis-le en une phrase, demande à l'utilisateur de décrire la situation, et arrête-toi là.

**S'il existe** :
1. Confirme en une phrase ce que tu as compris de la situation.
2. Compare la ligne `handoff-meta` (branche, commit) avec l'état actuel : `git rev-parse --abbrev-ref HEAD; git log --oneline <commit>..HEAD`. Si la branche a changé ou si des commits ont eu lieu depuis, signale-le en une ligne : le fichier est peut-être en retard sur le code. Si un résumé de dérive a déjà été fourni au démarrage, utilise-le au lieu de relancer git.
3. Propose de commencer la « Prochaine action immédiate ». Ne redemande pas ce qui est déjà décidé dans le fichier.
