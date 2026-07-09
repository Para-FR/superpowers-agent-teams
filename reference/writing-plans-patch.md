# Patch: writing-plans — Option 3 Agent Teams

**Fichier cible:** `plugins/cache/claude-plugins-official/superpowers/*/skills/writing-plans/SKILL.md`

**Date:** 2026-04-09

**Description:** Ajoute une 3ème option d'exécution "Agent Teams" dans le Execution Handoff du skill writing-plans.

## Ce qui change

Dans la section `## Execution Handoff`, remplacer le bloc existant (2 options) par 3 options.

## Contenu à injecter

Remplacer à partir de `After saving the plan, offer execution choice:` :

```markdown
## Execution Handoff

After saving the plan, offer execution choice:

**"Plan complete and saved to `docs/superpowers/plans/<filename>.md`. Three execution options:**

**1. Subagent-Driven (recommended)** - I dispatch a fresh subagent per task, review between tasks, fast iteration

**2. Inline Execution** - Execute tasks in this session using executing-plans, batch execution with checkpoints

**3. Agent Teams (parallel)** - Dispatch persistent team agents on independent tasks, parallel execution with coordination. Requires tasks with no shared files.

**Which approach?"**

**If Subagent-Driven chosen:**
- **REQUIRED SUB-SKILL:** Use superpowers:subagent-driven-development
- Fresh subagent per task + two-stage review

**If Inline Execution chosen:**
- **REQUIRED SUB-SKILL:** Use superpowers:executing-plans
- Batch execution with checkpoints for review

**If Agent Teams chosen:**
- **REQUIRED:** `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` environment variable must be set
- Analyze task dependencies from the plan — only tasks with **no shared files** can run in parallel
- Use `TeamCreate` to spin up one agent per independent task group
- Each agent gets: full task text, file structure context, testing commands
- Use `SendMessage` for coordination if agents discover shared concerns
- After all agents complete: run full test suite, review all changes together, resolve any conflicts
- Falls back to Subagent-Driven for tasks that have file dependencies
```
