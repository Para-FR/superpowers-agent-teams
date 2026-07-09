# superpowers-agent-teams

Patch maison pour le plugin [superpowers](https://github.com/anthropics/claude-code) de Claude Code.
Il rajoute un mode d'exécution **Agent Teams** : au lieu d'exécuter un plan tâche par tâche
séquentiellement, on lance plusieurs agents **persistants** qui bossent en parallèle sur des
tâches indépendantes et se coordonnent par messages. Toi = *team lead*.

Ce patch a été retiré des versions récentes de superpowers ; ce repo permet de le
**réinstaller sur n'importe quel poste** et de le **ré-appliquer après chaque mise à jour**
du plugin (chaque màj écrase le cache et supprime le patch).

## Ce que ça ajoute

Deux composantes :

1. **Le skill `agent-teams-development`** — la procédure complète : analyse des dépendances
   entre tâches, `TeamCreate`, création de la task list partagée, spawn des agents avec
   `team_name`, coordination via `SendMessage`, review, shutdown + `TeamDelete`.
2. **Un patch de `writing-plans`** — ajoute une 3ᵉ option « Agent Teams » dans le
   *Execution Handoff*, à côté de *Subagent-Driven* et *Inline Execution*.

> **Principe clé :** seules les tâches **sans fichiers partagés** peuvent tourner en parallèle
> (sinon conflits de merge garantis). Le skill fait l'analyse de dépendances et retombe sur
> le mode Subagent-Driven pour les tâches couplées.

## Prérequis

- Plugin **superpowers** installé (via le marketplace `claude-plugins-official`).
- Variable d'environnement runtime :
  ```bash
  export CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1   # à mettre dans ~/.zshrc
  ```

## Installation

### Automatique (recommandé)

```bash
git clone https://github.com/Para-FR/superpowers-agent-teams.git
cd superpowers-agent-teams
./install.sh
```

Le script :
1. détecte la version la plus récente du plugin dans
   `~/.claude/plugins/cache/claude-plugins-official/superpowers/`,
2. (re)crée le skill `agent-teams-development`,
3. patche `writing-plans/SKILL.md` de façon **chirurgicale et idempotente** (backup `.bak`
   automatique ; restauration si les ancres ne sont pas trouvées),
4. vérifie l'`env var`.

Pour cibler une version précise : `./install.sh /chemin/vers/superpowers/<version>`.

**Puis redémarre Claude Code** pour que le skill soit découvrable.

### Manuelle

Si tu préfères tout faire à la main (ou si le patch auto échoue sur une future version) :

1. **Copier le skill** dans le plugin courant :
   ```bash
   PLUGIN=~/.claude/plugins/cache/claude-plugins-official/superpowers/<version>
   mkdir -p "$PLUGIN/skills/agent-teams-development"
   cp skills/agent-teams-development/SKILL.md "$PLUGIN/skills/agent-teams-development/SKILL.md"
   ```
2. **Patcher `writing-plans/SKILL.md`** : suivre `reference/writing-plans-patch.md`
   (2 éditions chirurgicales). La version complète patchée est dans
   `reference/writing-plans-SKILL-patched.md` à titre de comparaison — **ne l'écrase pas
   telle quelle** par-dessus, tu perdrais les évolutions de la version courante.

## Maintenance

À **chaque mise à jour** du plugin superpowers, le cache est écrasé et le patch disparaît.
Il suffit de relancer `./install.sh` (idempotent, sans risque de doublon).

## ⚠️ Compatibilité de l'API harness

Ce skill a été écrit pour une API « Agent Teams » basée sur `TeamCreate` / `Agent({team_name})`
/ `TeamDelete`. Le harness Claude Code a depuis fait évoluer cette API :

- le paramètre `team_name` de l'outil `Agent` est aujourd'hui marqué *« Deprecated; ignored.
  The session has a single implicit team »* ;
- `TeamCreate` / `TeamDelete` ne sont plus exposés dans certaines versions (le modèle actuel
  spawn des agents nommés adressables via `SendMessage`, avec une task list partagée
  `TaskCreate` / `TaskList` / `TaskUpdate`).

Le skill est fourni **fidèle à l'original**. Selon ta version de Claude Code, il peut nécessiter
une adaptation des noms d'outils (retirer `TeamCreate`/`TeamDelete`, s'appuyer sur la *single
implicit team* + `SendMessage` + les `Task*`). Le reste de la procédure (analyse de dépendances,
parallélisme sur fichiers disjoints, coordination, review, cleanup) reste valable.

## Structure du repo

```
.
├── install.sh                                   # installeur idempotent
├── skills/
│   └── agent-teams-development/
│       └── SKILL.md                             # le skill complet
└── reference/
    ├── writing-plans-patch.md                   # les éditions chirurgicales à appliquer
    └── writing-plans-SKILL-patched.md           # writing-plans entièrement patché (référence)
```
