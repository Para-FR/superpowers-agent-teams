#!/usr/bin/env bash
#
# install.sh — Réinstalle le patch "Agent Teams" sur le plugin superpowers.
#
# Ce que fait ce script :
#   1. Détecte la version la plus récente du plugin superpowers dans le cache.
#   2. (Re)crée le skill `agent-teams-development` (ajout, sans risque).
#   3. Patche chirurgicalement `writing-plans/SKILL.md` (idempotent, avec backup).
#   4. Rappelle les prérequis runtime.
#
# Chaque mise à jour du plugin superpowers écrase le cache et supprime le patch.
# Relance simplement ce script après chaque màj.
#
# Usage :
#   ./install.sh                 # auto-détection de la dernière version
#   ./install.sh /chemin/plugin  # cible un dossier de version précis
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_BASE="${SUPERPOWERS_BASE:-$HOME/.claude/plugins/cache/claude-plugins-official/superpowers}"

say()  { printf '\033[1;36m▸ %s\033[0m\n' "$*"; }
ok()   { printf '\033[1;32m✓ %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m! %s\033[0m\n' "$*"; }
die()  { printf '\033[1;31m✗ %s\033[0m\n' "$*" >&2; exit 1; }

# ── 1. Localiser le plugin ────────────────────────────────────────────────
if [[ $# -ge 1 ]]; then
  PLUGIN_DIR="$1"
else
  [[ -d "$PLUGIN_BASE" ]] || die "Plugin superpowers introuvable dans : $PLUGIN_BASE
   Installe d'abord le plugin superpowers, ou passe le chemin en argument."
  # Dernière version par tri sémantique (ex. 6.1.1 > 6.1.0)
  PLUGIN_DIR="$(find "$PLUGIN_BASE" -maxdepth 1 -mindepth 1 -type d | sort -V | tail -1)"
fi
[[ -d "$PLUGIN_DIR/skills" ]] || die "Dossier skills introuvable dans : $PLUGIN_DIR"
say "Plugin ciblé : $PLUGIN_DIR"

# ── 2. (Re)créer le skill agent-teams-development ─────────────────────────
SKILL_DST="$PLUGIN_DIR/skills/agent-teams-development"
mkdir -p "$SKILL_DST"
cp "$SCRIPT_DIR/skills/agent-teams-development/SKILL.md" "$SKILL_DST/SKILL.md"
ok "Skill agent-teams-development installé → $SKILL_DST/SKILL.md"

# ── 3. Patcher writing-plans/SKILL.md (idempotent) ────────────────────────
WP="$PLUGIN_DIR/skills/writing-plans/SKILL.md"
[[ -f "$WP" ]] || die "writing-plans/SKILL.md introuvable : $WP"

if grep -q "agent-teams-development" "$WP"; then
  ok "writing-plans déjà patché — rien à faire."
else
  cp "$WP" "$WP.bak"
  say "Backup créé : $WP.bak"

  perl -0777 -i -pe '
    # (a) Ligne header du template de plan : ajoute la 3e sous-skill
    s/\Qsuperpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan\E/superpowers:subagent-driven-development (recommended), superpowers:executing-plans, or superpowers:agent-teams-development (parallel with Agent Teams) to implement this plan/g;

    # (b) Compteur d options : Two -> Three
    s/\QTwo execution options:\E/Three execution options:/g;

    # (c) Insère l Option 3 juste avant "Which approach?"
    s/(\n)(\*\*Which approach\?"\*\*)/\n**3. Agent Teams (parallel)** - Dispatch persistent team agents on independent tasks, parallel execution with coordination. Requires tasks with no shared files.\n\1\2/;

    # (d) Ajoute le bloc "If Agent Teams chosen" après le bloc Inline
    s/(- Batch execution with checkpoints for review\n)/$1\n**If Agent Teams chosen:**\n- **REQUIRED SUB-SKILL:** Use superpowers:agent-teams-development\n- **REQUIRED:** `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` environment variable must be set\n- Uses `TeamCreate` + `Agent` with `team_name` parameter + `SendMessage` — NOT regular parallel Agent dispatch\n- Parallel execution of independent tasks with persistent, coordinating agents\n/;
  ' "$WP"

  # Vérification : les 4 marqueurs attendus doivent être présents
  if grep -q "agent-teams-development" "$WP" \
     && grep -q "Three execution options" "$WP" \
     && grep -q "3. Agent Teams (parallel)" "$WP" \
     && grep -q "If Agent Teams chosen" "$WP"; then
    ok "writing-plans patché (3 options d'exécution)."
  else
    warn "Le patch automatique n'a pas retrouvé toutes les ancres (la structure du"
    warn "fichier a peut-être changé dans cette version de superpowers)."
    warn "Restauration du backup. Applique le patch à la main :"
    warn "  → voir reference/writing-plans-patch.md"
    mv "$WP.bak" "$WP"
  fi
fi

# ── 4. Prérequis runtime ──────────────────────────────────────────────────
echo
say "Prérequis runtime :"
if [[ "${CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS:-}" == "1" ]]; then
  ok "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1 est actif dans ce shell."
else
  warn "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS n'est pas à 1."
  warn "Ajoute à ton ~/.zshrc :  export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1"
fi

echo
ok "Terminé. Redémarre Claude Code pour que le skill soit découvrable."
