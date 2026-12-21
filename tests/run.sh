#!/usr/bin/env bash
# Tests du Handoff System : ./tests/run.sh  (nécessite git, jq ; node ou python3)
set -u
REPO="$(cd "$(dirname "$0")/.." && pwd)"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
export HOME="$T/home" XDG_STATE_HOME="$T/state" XDG_CONFIG_HOME="$T/config"
unset CLAUDE_PROJECT_DIR GEMINI_PROJECT_DIR CODEX_HOME HANDOFF_AUTO HANDOFF_AUTO_MINUTES HANDOFF_FILE
mkdir -p "$HOME"
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); printf '  ok   %s\n' "$1"; }
ko()  { FAIL=$((FAIL+1)); printf '  FAIL %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; fi; }

echo "== installation globale"
mkdir -p "$HOME/.claude"
echo '{"model":"opus","hooks":{"Stop":[{"hooks":[{"type":"command","command":"echo autre"}]}]}}' > "$HOME/.claude/settings.json"
mkdir -p "$HOME/.claude/commands"
printf -- '---\n---\n<!-- Handoff System -->\nancienne\n' > "$HOME/.claude/commands/handoff.md"
bash "$REPO/install.sh" >/dev/null 2>&1
bash "$REPO/install.sh" >/dev/null 2>&1   # deux fois : doit rester idempotent
S="$HOME/.claude/settings.json"
check "réglage existant conservé"           '[ "$(jq -r .model "$S")" = opus ]'
check "hook tiers conservé"                 '[ "$(jq "[.hooks.Stop[].hooks[] | select(.command==\"echo autre\")] | length" "$S")" = 1 ]'
check "un seul SessionStart à nous"         '[ "$(jq "[.hooks.SessionStart[].hooks[] | select(.command|test(\"handoff-system\"))] | length" "$S")" = 1 ]'
check "un seul Stop à nous"                 '[ "$(jq "[.hooks.Stop[].hooks[] | select(.command|test(\"handoff-system\"))] | length" "$S")" = 1 ]'
check "skill Claude installée"              '[ -f "$HOME/.claude/skills/handoff/SKILL.md" ]'
check "ancienne commande retirée"           '[ ! -f "$HOME/.claude/commands/handoff.md" ]'
check "skills .agents installées"           '[ -f "$HOME/.agents/skills/init-context/SKILL.md" ]'
check "hooks Codex"                         '[ "$(jq "[.hooks[][].hooks[]] | length" "$HOME/.codex/hooks.json")" = 2 ]'
check "hook Gemini (SessionStart seul)"     '[ "$(jq ".hooks | keys | join(\",\")" -r "$HOME/.gemini/settings.json")" = SessionStart ]'
check "commandes Gemini"                    '[ -f "$HOME/.gemini/commands/handoff.toml" ]'
check "commande handoff"                    '"$HOME/.local/bin/handoff" version | grep -q "^2\."'

echo "== projet de test"
P="$T/proj"; mkdir -p "$P"; cd "$P"
git init -q -b main; git config user.email t@t; git config user.name t
echo a > a.txt; git add .; git commit -qm init
H="$HOME/.handoff-system/bin/handoff"

out="$(echo '{"source":"startup"}' | bash "$H" hook session-start --tool claude)"
check "sans CONTEXT.md : une ligne d'aide"  'echo "$out" | grep -q "Pas encore de CONTEXT.md"'

C=$(git rev-parse --short HEAD)
cat > CONTEXT.md <<EOF
<!-- handoff-meta branch=main commit=$C date=2026-12-21T10:00 by=Claude Code -->
# CONTEXT HANDOFF — test
> **TL;DR** : on teste "les guillemets" et \\ les barres	et tabulations
## Prochaine action immédiate 🎯
Écrire b.txt
EOF
echo b > b.txt; git add b.txt; git commit -qm "ajoute b"; git checkout -qb feature
out="$(echo '{"source":"startup"}' | bash "$H" hook session-start --tool claude)"
check "contenu injecté"                     'echo "$out" | grep -q "Écrire b.txt"'
check "dérive : branche"                    'echo "$out" | grep -q "main → feature"'
check "dérive : commits"                    'echo "$out" | grep -q "1 commit(s)"'
js="$(echo '{"source":"startup"}' | bash "$H" hook session-start --tool gemini)"
check "Gemini : JSON valide"                'echo "$js" | jq -e .hookSpecificOutput.additionalContext >/dev/null'
check "Gemini : texte intact"               'echo "$js" | jq -r .hookSpecificOutput.additionalContext | grep -q "\"les guillemets\""'

echo "== passation automatique (hook stop)"
export HANDOFF_AUTO_MINUTES=0
echo '{"source":"startup"}' | bash "$H" hook session-start >/dev/null
echo '{}' | bash "$H" hook stop 2>/dev/null; check "rien modifié : pas de déclenchement" '[ $? -eq 0 ]'
touch -d '2 hours ago' CONTEXT.md 2>/dev/null || touch -t 202001010000 CONTEXT.md
echo c > a.txt
echo '{"stop_hook_active":true}' | bash "$H" hook stop 2>/dev/null; check "stop_hook_active : pas de boucle" '[ $? -eq 0 ]'
msg="$(echo '{}' | bash "$H" hook stop 2>&1 >/dev/null)"; rc=$?
check "travail fait : déclenche (code 2)"   '[ $rc -eq 2 ] && echo "$msg" | grep -q "skill handoff"'
echo '{}' | bash "$H" hook stop 2>/dev/null; check "pas deux fois pour le même état" '[ $? -eq 0 ]'
HANDOFF_AUTO=off bash -c 'echo d > a.txt; echo "{}" | bash "'"$H"'" hook stop' 2>/dev/null; check "HANDOFF_AUTO=off respecté" '[ $? -eq 0 ]'
export HANDOFF_AUTO_MINUTES=45
echo e > a.txt
echo '{}' | bash "$H" hook stop 2>/dev/null; check "délai minimal respecté" '[ $? -eq 0 ]'

echo "== export / import"
bash "$H" export a.txt --stdout > "$T/bundle.md"
check "export : contexte + fichier"         'grep -q "Écrire b.txt" "$T/bundle.md" && grep -q -- "--- a.txt ---" "$T/bundle.md"'
check "export : état git"                   'grep -q "Branche : feature" "$T/bundle.md"'
cat > "$T/reponse.md" <<'EOF'
Voici le fichier mis à jour :

~~~~markdown
<!-- handoff-meta branch=feature commit=abc1234 date=2026-12-21T11:00 by=ChatGPT -->
# CONTEXT HANDOFF — retour web
> **TL;DR** : fait sur ChatGPT
```bash
echo bloc imbriqué
```
## Prochaine action immédiate 🎯
Tester
~~~~

Bonne continuation !
EOF
bash "$H" import "$T/reponse.md" >/dev/null
check "import : bloc extrait"               'head -1 CONTEXT.md | grep -q "by=ChatGPT" && grep -q "echo bloc imbriqué" CONTEXT.md'
check "import : texte autour ignoré"        '! grep -q "Bonne continuation" CONTEXT.md'
check "import : sauvegarde"                 'ls "$XDG_STATE_HOME"/handoff-system/*/CONTEXT.*.md >/dev/null 2>&1'
printf '# CONTEXT HANDOFF — brut\nTL;DR\n' | bash "$H" import >/dev/null
check "import brut : meta ajoutée"          'head -1 CONTEXT.md | grep -q "by=import"'
printf 'rien à voir\n' | bash "$H" import >/dev/null 2>&1; check "import invalide refusé" '[ $? -ne 0 ] && grep -q "brut" CONTEXT.md'

echo "== installation projet + désinstallation"
printf '# Mon projet\n\nRègles maison.\n' > AGENTS.md
bash "$REPO/install.sh" --project "$P" --tools claude,codex >/dev/null 2>&1
bash "$REPO/install.sh" --project "$P" --tools claude,codex >/dev/null 2>&1
check "bloc AGENTS.md unique"               '[ "$(grep -c "handoff-system:start" AGENTS.md)" = 1 ] && grep -q "Règles maison" AGENTS.md'
check "hooks projet Claude (local)"         'jq -e .hooks.SessionStart "$P/.claude/settings.local.json" >/dev/null'
check "pas de Gemini demandé"               '[ ! -d "$P/.gemini" ]'
bash "$REPO/install.sh" --uninstall --project "$P" >/dev/null 2>&1
check "projet : bloc retiré, reste intact"  '! grep -q handoff-system AGENTS.md && grep -q "Règles maison" AGENTS.md'
check "projet : réglages Claude supprimés"  '[ ! -f "$P/.claude/settings.local.json" ]'
check "projet : CONTEXT.md conservé"        '[ -f CONTEXT.md ]'
bash "$REPO/install.sh" --uninstall >/dev/null 2>&1
check "global : hooks retirés"              '! grep -q handoff-system "$S" && [ "$(jq -r .model "$S")" = opus ]'
check "global : skills retirées"            '[ ! -d "$HOME/.claude/skills/handoff" ] && [ ! -d "$HOME/.agents/skills/handoff" ]'
check "global : script retiré"              '[ ! -e "$HOME/.local/bin/handoff" ] && [ ! -d "$HOME/.handoff-system" ]'

echo "== repli python3 (sans node)"
echo '{"model":"opus"}' > "$S"
HANDOFF_JSON_RUNNER=python3 bash "$REPO/install.sh" --tools claude >/dev/null 2>&1
HANDOFF_JSON_RUNNER=python3 bash "$REPO/install.sh" --tools claude >/dev/null 2>&1
check "python3 : un seul hook par événement" '[ "$(jq "[.hooks[][].hooks[]] | length" "$S")" = 2 ] && [ "$(jq -r .model "$S")" = opus ]'
HANDOFF_JSON_RUNNER=python3 bash "$REPO/install.sh" --uninstall >/dev/null 2>&1
check "python3 : désinstallation propre"     '[ "$(jq -c . "$S")" = "{\"model\":\"opus\"}" ]'

echo
echo "$PASS réussis, $FAIL échoués"
[ $FAIL -eq 0 ]
