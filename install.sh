#!/usr/bin/env bash
# Handoff System — Auteur : Aurélien Moote - Moo - 2026 — Licence MIT
# https://github.com/auremoo/handoff-system
#
# Installe le Handoff System pour Claude Code, Codex et Gemini CLI.
#
#   ./install.sh                       pour tous tes projets (recommandé)
#   ./install.sh --project [dossier]   pour un seul projet (dossier courant par défaut)
#   ./install.sh --tools claude,codex  seulement certains outils
#   ./install.sh --no-hooks            sans automatisme (skills + instructions seulement)
#   ./install.sh --uninstall [--project [dossier]]
#
# Sans clone :  curl -fsSL https://raw.githubusercontent.com/auremoo/handoff-system/main/install.sh | bash

set -eu

REPO_URL="https://github.com/auremoo/handoff-system"
HOME_DIR="$HOME/.handoff-system"

MODE="global"; PROJECT=""; TOOLS="claude,codex,gemini"; HOOKS=1; ACTION="install"
while [ $# -gt 0 ]; do
  case "$1" in
    --global)    MODE="global"; shift ;;
    --project)   MODE="project"; shift
                 if [ $# -gt 0 ] && [ "${1#--}" = "$1" ]; then PROJECT="$1"; shift; fi ;;
    --tools)     TOOLS="${2:?liste attendue, ex. claude,codex}"; shift 2 ;;
    --no-hooks)  HOOKS=0; shift ;;
    --uninstall) ACTION="uninstall"; shift ;;
    -h|--help)   sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Option inconnue : $1" >&2; exit 1 ;;
  esac
done
has_tool() { case ",$TOOLS," in *",$1,"*) return 0 ;; *) return 1 ;; esac; }

say()  { printf '  %s\n' "$*"; }
warn() { printf '  ⚠ %s\n' "$*" >&2; }

# ---------------------------------------------------------------- sources

SRC=""
script_dir=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
if [ -n "$script_dir" ] && [ -f "$script_dir/bin/handoff" ] && [ -d "$script_dir/skills" ]; then
  SRC="$script_dir"
elif [ "$ACTION" = "install" ]; then
  command -v git >/dev/null 2>&1 || { echo "git est nécessaire pour télécharger le Handoff System." >&2; exit 1; }
  SRC="$(mktemp -d)"
  trap 'rm -rf "$SRC"' EXIT
  git clone --quiet --depth 1 "$REPO_URL" "$SRC"
fi

# ---------------------------------------------------------------- cibles

if [ "$MODE" = "project" ]; then
  P="$(cd "${PROJECT:-.}" && pwd)"
  CLAUDE_DIR="$P/.claude"; CLAUDE_SETTINGS="$CLAUDE_DIR/settings.local.json"
  AGENTS_SKILLS="$P/.agents/skills"
  CODEX_DIR="$P/.codex"; GEMINI_DIR="$P/.gemini"
  echo "Handoff System — $ACTION pour le projet $P"
else
  P=""
  CLAUDE_DIR="$HOME/.claude"; CLAUDE_SETTINGS="$CLAUDE_DIR/settings.json"
  AGENTS_SKILLS="$HOME/.agents/skills"
  CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"; GEMINI_DIR="$HOME/.gemini"
  echo "Handoff System — $ACTION pour tous tes projets"
fi

HANDOFF_BIN="$HOME_DIR/bin/handoff"
HOOK_PATH="$HANDOFF_BIN"
command -v cygpath >/dev/null 2>&1 && HOOK_PATH="$(cygpath -m "$HANDOFF_BIN")"

# ---------------------------------------------------------------- fusion JSON

# Ajoute ou retire nos hooks d'un fichier de réglages JSON, sans toucher au reste.
# Nos entrées sont reconnues à leur commande (« handoff-system … hook »).
json_hooks() {  # $1=fichier $2=outil $3=install|uninstall
  local file="$1" tool="$2" act="$3" runner="${HANDOFF_JSON_RUNNER:-}"
  if [ -n "$runner" ]; then :
  elif command -v node >/dev/null 2>&1; then runner="node"
  elif command -v python3 >/dev/null 2>&1 && python3 -c 'import json' >/dev/null 2>&1; then runner="python3"
  fi
  if [ -z "$runner" ]; then
    warn "ni node ni python3 : hooks non écrits dans $file (voir le README pour les ajouter à la main)"
    return 0
  fi
  mkdir -p "$(dirname "$file")"
  if [ "$runner" = "node" ]; then
    node - "$file" "$tool" "$act" "$HOOK_PATH" <<'JS'
const fs = require('fs');
const [file, tool, act, hp] = process.argv.slice(2);
let cfg = {};
if (fs.existsSync(file)) {
  const raw = fs.readFileSync(file, 'utf8').trim();
  if (raw) { try { cfg = JSON.parse(raw); } catch (e) { console.error(`  ⚠ ${file} n'est pas du JSON valide, fichier laissé intact`); process.exit(0); } }
}
const ours = h => typeof h.command === 'string' && h.command.includes('handoff-system') && h.command.includes(' hook ');
const events = { 'SessionStart': 'session-start', 'Stop': 'stop' };
if (tool === 'gemini') delete events.Stop;
cfg.hooks = cfg.hooks || {};
for (const ev of ['SessionStart', 'Stop']) {
  let groups = (cfg.hooks[ev] || []).map(g => ({ ...g, hooks: (g.hooks || []).filter(h => !ours(h)) }))
                                     .filter(g => g.hooks.length);
  if (act === 'install' && events[ev]) {
    const h = { type: 'command', command: `bash "${hp}" hook ${events[ev]} --tool ${tool}` };
    if (tool === 'gemini') { h.name = `handoff-${events[ev]}`; h.timeout = 10000; }
    groups.push({ hooks: [h] });
  }
  if (groups.length) cfg.hooks[ev] = groups; else delete cfg.hooks[ev];
}
if (!Object.keys(cfg.hooks).length) delete cfg.hooks;
if (!Object.keys(cfg).length && act === 'uninstall') { if (fs.existsSync(file)) fs.unlinkSync(file); process.exit(0); }
fs.writeFileSync(file, JSON.stringify(cfg, null, 2) + '\n');
JS
  else
    python3 - "$file" "$tool" "$act" "$HOOK_PATH" <<'PY'
import json, os, sys
file, tool, act, hp = sys.argv[1:5]
cfg = {}
if os.path.exists(file):
    raw = open(file, encoding='utf-8').read().strip()
    if raw:
        try: cfg = json.loads(raw)
        except Exception:
            print(f"  ⚠ {file} n'est pas du JSON valide, fichier laissé intact", file=sys.stderr); sys.exit(0)
ours = lambda h: isinstance(h.get('command'), str) and 'handoff-system' in h['command'] and ' hook ' in h['command']
events = {'SessionStart': 'session-start', 'Stop': 'stop'}
if tool == 'gemini': events.pop('Stop')
hooks = cfg.setdefault('hooks', {})
for ev in ('SessionStart', 'Stop'):
    groups = [dict(g, hooks=[h for h in g.get('hooks', []) if not ours(h)]) for g in hooks.get(ev, [])]
    groups = [g for g in groups if g['hooks']]
    if act == 'install' and ev in events:
        h = {'type': 'command', 'command': f'bash "{hp}" hook {events[ev]} --tool {tool}'}
        if tool == 'gemini': h.update(name=f'handoff-{events[ev]}', timeout=10000)
        groups.append({'hooks': [h]})
    if groups: hooks[ev] = groups
    else: hooks.pop(ev, None)
if not hooks: cfg.pop('hooks', None)
if not cfg and act == 'uninstall':
    if os.path.exists(file): os.remove(file)
    sys.exit(0)
with open(file, 'w', encoding='utf-8') as f:
    json.dump(cfg, f, indent=2, ensure_ascii=False); f.write('\n')
PY
  fi
}

# ---------------------------------------------------------------- bloc d'instructions

# Insère (ou remplace) le bloc entre les marqueurs handoff-system dans un fichier Markdown.
block_set() {  # $1=fichier $2=install|uninstall
  local f="$1" act="$2" tmp
  if [ -f "$f" ]; then
    tmp="$(mktemp)"
    awk '/<!-- handoff-system:start -->/{skip=1} !skip{print} /<!-- handoff-system:end -->/{skip=0}' "$f" > "$tmp"
    # retire les lignes vides laissées en fin de fichier
    awk '{a[NR]=$0} END{n=NR; while(n>0 && a[n]=="") n--; for(i=1;i<=n;i++) print a[i]}' "$tmp" > "$tmp.2" && mv "$tmp.2" "$tmp"
  else
    [ "$act" = "install" ] || return 0
    tmp="$(mktemp)"
  fi
  if [ "$act" = "install" ]; then
    { [ -s "$tmp" ] && { cat "$tmp"; echo; }; cat "$SRC/templates/agents-block.md"; } > "$tmp.new"
    mkdir -p "$(dirname "$f")"; mv "$tmp.new" "$f"
  else
    if [ -s "$tmp" ]; then mv "$tmp" "$f"; else rm -f "$f"; fi
  fi
  rm -f "$tmp" "$tmp.new"
}

# ---------------------------------------------------------------- étapes

install_skill() {  # $1=dossier de skills
  for s in handoff init-context; do
    mkdir -p "$1/$s"
    cp "$SRC/skills/$s/SKILL.md" "$1/$s/SKILL.md"
  done
}

remove_skill() {
  for s in handoff init-context; do
    if [ -f "$1/$s/SKILL.md" ] && grep -q "Handoff System" "$1/$s/SKILL.md"; then rm -rf "${1:?}/$s"; fi
  done
}

# Ancienne version : commandes .claude/commands/{handoff,init-context}.md
remove_legacy() {
  for s in handoff init-context; do
    local f="$CLAUDE_DIR/commands/$s.md"
    if [ -f "$f" ] && grep -q "Handoff System" "$f"; then rm -f "$f"; say "ancienne commande retirée : $f"; fi
  done
}

do_install() {
  # 1. le script, toujours au même endroit
  mkdir -p "$HOME_DIR/bin"
  cp "$SRC/bin/handoff" "$HANDOFF_BIN"; chmod +x "$HANDOFF_BIN"
  local wrapper_dir="$HOME/.local/bin"
  mkdir -p "$wrapper_dir"
  printf '#!/usr/bin/env bash\nexec bash "%s" "$@"\n' "$HANDOFF_BIN" > "$wrapper_dir/handoff"
  chmod +x "$wrapper_dir/handoff"
  say "commande : $wrapper_dir/handoff"
  case ":$PATH:" in *":$wrapper_dir:"*) ;; *) warn "$wrapper_dir n'est pas dans ton PATH : ajoute-le pour taper « handoff » directement" ;; esac

  # 2. outils
  if has_tool claude; then
    remove_legacy
    install_skill "$CLAUDE_DIR/skills"
    [ $HOOKS -eq 1 ] && json_hooks "$CLAUDE_SETTINGS" claude install
    say "Claude Code : /handoff, /init-context$( [ $HOOKS -eq 1 ] && echo ", chargement auto + passation auto ($CLAUDE_SETTINGS)")"
  fi
  if has_tool codex || has_tool gemini; then
    install_skill "$AGENTS_SKILLS"
  fi
  if has_tool codex; then
    [ $HOOKS -eq 1 ] && json_hooks "$CODEX_DIR/hooks.json" codex install
    say "Codex : \$handoff, \$init-context$( [ $HOOKS -eq 1 ] && echo ", chargement auto + passation auto ($CODEX_DIR/hooks.json, à approuver avec /hooks)")"
  fi
  if has_tool gemini; then
    mkdir -p "$GEMINI_DIR/commands"
    cp "$SRC/adapters/gemini/commands/"*.toml "$GEMINI_DIR/commands/"
    [ $HOOKS -eq 1 ] && json_hooks "$GEMINI_DIR/settings.json" gemini install
    say "Gemini CLI : /handoff, /init-context$( [ $HOOKS -eq 1 ] && echo ", chargement auto ($GEMINI_DIR/settings.json)")"
  fi

  # 3. instructions pour les outils sans hooks
  if [ "$MODE" = "project" ]; then
    block_set "$P/AGENTS.md" install
    say "AGENTS.md : consignes de passation pour les autres assistants (Cursor, Copilot…)"
    if [ $HOOKS -eq 0 ]; then
      if has_tool claude && { [ -f "$P/CLAUDE.md" ] && ! grep -q '^@AGENTS.md' "$P/CLAUDE.md"; }; then block_set "$P/CLAUDE.md" install; fi
      if has_tool gemini && [ -f "$P/GEMINI.md" ]; then block_set "$P/GEMINI.md" install; fi
    fi
  elif [ $HOOKS -eq 0 ]; then
    has_tool claude && block_set "$CLAUDE_DIR/CLAUDE.md" install
    has_tool codex  && block_set "$CODEX_DIR/AGENTS.md" install
    has_tool gemini && block_set "$GEMINI_DIR/GEMINI.md" install
  fi

  echo "Terminé. Redémarre tes sessions en cours pour que les changements soient pris en compte."
}

do_uninstall() {
  remove_skill "$CLAUDE_DIR/skills"; remove_legacy
  remove_skill "$AGENTS_SKILLS"
  rm -f "$GEMINI_DIR/commands/handoff.toml" "$GEMINI_DIR/commands/init-context.toml"
  [ -f "$CLAUDE_SETTINGS" ]          && json_hooks "$CLAUDE_SETTINGS" claude uninstall
  [ -f "$CODEX_DIR/hooks.json" ]     && json_hooks "$CODEX_DIR/hooks.json" codex uninstall
  [ -f "$GEMINI_DIR/settings.json" ] && json_hooks "$GEMINI_DIR/settings.json" gemini uninstall
  if [ "$MODE" = "project" ]; then
    for f in AGENTS.md CLAUDE.md GEMINI.md; do [ -f "$P/$f" ] && block_set "$P/$f" uninstall; done
    say "désinstallé du projet (le script reste dans $HOME_DIR ; CONTEXT.md n'est pas touché)"
  else
    for f in "$CLAUDE_DIR/CLAUDE.md" "$CODEX_DIR/AGENTS.md" "$GEMINI_DIR/GEMINI.md"; do [ -f "$f" ] && block_set "$f" uninstall; done
    rm -rf "$HOME_DIR"
    if [ -f "$HOME/.local/bin/handoff" ] && grep -q "handoff-system" "$HOME/.local/bin/handoff"; then rm -f "$HOME/.local/bin/handoff"; fi
    say "désinstallé (les CONTEXT.md de tes projets ne sont pas touchés)"
  fi
}

if [ "$ACTION" = "install" ]; then do_install; else do_uninstall; fi
