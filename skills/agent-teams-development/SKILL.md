---
name: agent-teams-development
description: Execute implementation plans using Agent Teams for parallel task execution with persistent, coordinating agents
---

# Agent Teams Development

Execute a plan by dispatching persistent team agents that work on independent tasks in parallel.

**REQUIRED:** The environment variable `CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS=1` must be set.

**Why Agent Teams:** When a plan has independent tasks (no shared files), running them sequentially wastes time. Agent Teams lets you spin up persistent agents that each take a task, work in parallel, and coordinate through messaging. You act as team lead — you create the team, assign tasks, and review results.

**Core principle:** TeamCreate + parallel persistent agents + shared task list = fast parallel execution with coordination

**Critical distinction:** This skill uses `TeamCreate` + `Agent` with `team_name` parameter + `SendMessage`. This is NOT the same as dispatching multiple `Agent` calls in parallel (which creates isolated, non-communicating agents). Team agents are persistent, can message each other, and share a task list.

## When to Use

- Plan has 2+ tasks with **no shared files** between them
- You want parallel execution (not sequential)
- Tasks may benefit from coordination (shared types, interfaces, etc.)

**Do NOT use when:**
- Tasks share files (merge conflicts guaranteed)
- Tasks are tightly coupled (output of one feeds into another)
- Only 1-2 tasks in the plan (overhead not worth it)

## Prerequisites

Verify the env var is set before proceeding:
```bash
echo $CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS
```
If not set, tell the user to set it and restart Claude Code.

## The Process

### Step 1: Analyze Task Dependencies

Read the plan. For each task, extract the list of files it creates or modifies. Build a dependency matrix:

- Tasks that touch **no common files** = independent = can run in parallel
- Tasks that share **any file** = dependent = must run sequentially (fall back to subagent-driven)

Group independent tasks into parallel batches. Dependent tasks go into a sequential queue after.

### Step 2: Create the Team

```
TeamCreate({
  team_name: "plan-<feature-name>",
  description: "Executing <feature-name> implementation plan"
})
```

### Step 3: Create Tasks in the Shared Task List

Use `TaskCreate` for each task from the plan. Include the full task text — do NOT make agents read the plan file.

```
TaskCreate({
  title: "Task 1: <component name>",
  description: "<full task text from the plan, including all steps, file paths, code blocks, test commands>"
})
```

Repeat for all tasks.

### Step 4: Spawn Team Agents

For each independent task, spawn ONE agent with `team_name` and `name`:

```
Agent({
  team_name: "plan-<feature-name>",
  name: "task-1-<short-name>",
  description: "Implement Task 1",
  prompt: "You are an implementer on the team 'plan-<feature-name>'. 

Your assignment: Task 1 — <component name>

<FULL TASK TEXT FROM PLAN — all steps, code, file paths, test commands>

## Instructions
1. Read the task list with TaskList to see your assigned task
2. Mark your task as in_progress with TaskUpdate
3. Implement following TDD: write failing test first, then implement, then verify
4. Run all tests for your task and make sure they pass
5. Commit your changes with a descriptive message
6. Mark your task as completed with TaskUpdate
7. Send a summary to the team lead: what you did, files changed, tests passing

## Important
- Do NOT touch files outside your task scope
- If you discover a shared concern, send a message to the team lead via SendMessage instead of fixing it yourself
- Use SendMessage(to: 'team-lead') to report completion or ask questions",
  mode: "auto"
})
```

**IMPORTANT:** Spawn all independent task agents in a **single message** with multiple Agent tool calls. This is what triggers actual parallel execution.

### Step 5: Wait and Coordinate

Team agents send you messages automatically when they:
- Complete their task
- Have questions
- Discover shared concerns

**Your role as team lead:**
- Answer questions via `SendMessage(to: "<agent-name>")`
- If an agent discovers a conflict, pause the conflicting agent and resolve
- Track progress via `TaskList`
- Do NOT poll or sleep — messages arrive automatically

### Step 6: Review Results

Once all agents report completion:

1. Run the full test suite to verify no conflicts
2. Review all changes (git diff) for quality and consistency
3. Check for any integration issues between parallel changes
4. If issues found, send fix instructions to the relevant agent via `SendMessage`

### Step 7: Sequential Tasks (if any)

If some tasks had file dependencies and were queued for sequential execution, run them now using the same team — dispatch one agent at a time for these.

### Step 8: Cleanup

Shut down all teammates:
```
SendMessage({
  to: "*",
  message: { type: "shutdown_request" }
})
```

Then delete the team:
```
TeamDelete()
```

## Example

```
Plan has 5 tasks:
- Task 1: API routes (files: src/api/users.ts, src/api/types.ts)
- Task 2: Database schema (files: src/db/schema.ts, src/db/migrations/001.ts) 
- Task 3: Auth middleware (files: src/middleware/auth.ts, src/api/types.ts)
- Task 4: Frontend components (files: src/components/UserList.tsx, src/components/UserCard.tsx)
- Task 5: E2E tests (files: tests/e2e/users.test.ts) — depends on Tasks 1-4

Dependency analysis:
- Task 1 and Task 3 share src/api/types.ts → DEPENDENT (sequential)
- Task 2 is independent
- Task 4 is independent  
- Task 5 depends on all → LAST

Execution plan:
- Parallel batch 1: Task 1, Task 2, Task 4 (independent)
- Sequential after batch 1: Task 3 (shares file with Task 1)
- Sequential last: Task 5 (depends on everything)

→ TeamCreate
→ TaskCreate x5
→ Agent x3 in single message (Tasks 1, 2, 4)
→ Wait for completion
→ Agent x1 (Task 3)
→ Wait for completion
→ Agent x1 (Task 5)
→ Full test suite
→ Shutdown + TeamDelete
```

## Red Flags

**Never:**
- Dispatch team agents using `Agent` without `team_name` parameter (that's regular parallel agents, not teams)
- Put tasks with shared files in the same parallel batch
- Let agents fix files outside their scope
- Skip the dependency analysis
- Skip the full test suite after all agents complete
- Ignore agent messages (they arrive automatically)
- Force shutdown before agents finish

**If an agent fails:**
- Read the error in their message
- Send fix instructions via `SendMessage`
- If unrecoverable, shut down that agent and dispatch a new one for the same task

## Integration

**Referenced by:**
- superpowers:writing-plans (Option 3: Agent Teams)

**Should be used with:**
- superpowers:using-git-worktrees — isolate the workspace first
- superpowers:verification-before-completion — verify after all agents finish
- superpowers:finishing-a-development-branch — complete after all tasks done
