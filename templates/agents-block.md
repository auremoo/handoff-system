<!-- handoff-system:start -->
## Passation entre assistants IA (Handoff System)

Ce projet utilise `CONTEXT.md` (à la racine) comme fichier de passation, partagé entre plusieurs assistants (Claude, Codex, Gemini, ChatGPT…).

- En début de session, si `CONTEXT.md` existe et que son contenu n'est pas déjà dans ton contexte, lis-le et propose de reprendre à la « Prochaine action immédiate ». Ne redemande pas ce qui y est décidé.
- Quand l'utilisateur parle de « handoff », de « passation » ou de passer sur un autre outil, ou quand une étape importante est terminée, mets `CONTEXT.md` à jour avec la skill `handoff` (à défaut, suis `.agents/skills/handoff/SKILL.md` ou `~/.agents/skills/handoff/SKILL.md`).
<!-- handoff-system:end -->
