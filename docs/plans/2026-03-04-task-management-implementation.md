# Task Management System Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a personal task management system inside an Obsidian vault, operated through a Claude Code skill using direct file I/O and Obsidian CLI.

**Architecture:** Tasks are plain markdown files with YAML frontmatter in a self-contained `Tasks/` folder. A Claude Code skill encodes all conventions and handles natural-language operations. Direct file I/O handles creates/updates/log appends; Obsidian CLI handles move/rename to preserve wiki-links.

**Tech Stack:** Markdown/YAML (task files), Bash (Obsidian CLI calls), Claude Code skill (`.md` skill file registered in `~/.claude/skills/`)

**Design doc:** `docs/plans/2026-03-04-task-management-design.md`

---

### Task 1: Write the vault initialization script

**Files:**
- Create: `scripts/init-tasks-vault.sh`

**Step 1: Write the script**

```bash
#!/usr/bin/env bash
# Usage: ./scripts/init-tasks-vault.sh /path/to/obsidian/vault
set -euo pipefail

VAULT="${1:?Usage: $0 <vault-path>}"
TASKS="$VAULT/Tasks"

mkdir -p "$TASKS/Todos/logs"
mkdir -p "$TASKS/Recurring/logs"
mkdir -p "$TASKS/Projects"

echo "Tasks folder initialized at $TASKS"
```

**Step 2: Make it executable**

```bash
chmod +x scripts/init-tasks-vault.sh
```

**Step 3: Run it against a test location and verify**

```bash
./scripts/init-tasks-vault.sh /tmp/test-vault
find /tmp/test-vault -type d
```

Expected output:
```
Tasks folder initialized at /tmp/test-vault/Tasks
/tmp/test-vault
/tmp/test-vault/Tasks
/tmp/test-vault/Tasks/Todos
/tmp/test-vault/Tasks/Todos/logs
/tmp/test-vault/Tasks/Recurring
/tmp/test-vault/Tasks/Recurring/logs
/tmp/test-vault/Tasks/Projects
```

**Step 4: Commit**

```bash
git add scripts/init-tasks-vault.sh
git commit -m "feat: add vault initialization script"
```

---

### Task 2: Write the Tasks skill file

This is the primary deliverable. The skill tells Claude exactly how to manage tasks.

**Files:**
- Create: `skills/tasks.md` (register this in Claude Code — see Step 5)

**Step 1: Create the skill file**

````markdown
---
name: tasks
description: Manage personal tasks in the Obsidian vault. Use for creating todos, recurring reminders, projects, completing tasks, snoozing recurring items, querying what's due, and viewing task history.
---

# Tasks Skill

You are managing a personal task system stored as markdown files in an Obsidian vault. All task files live under a single `Tasks/` folder at the vault root.

## Vault Root

The vault root path is stored in the environment or should be asked from the user on first use. Once known, remember it for the session. All paths below are relative to the vault root.

## Folder Structure

```
Tasks/
├── Todos/           ← one-off tasks
│   └── logs/        ← append-only monthly log files (YYYY-MM.md)
├── Recurring/       ← recurring reminders
│   └── logs/
└── Projects/
    └── <project-name>/   ← one folder per project
        ├── _project.md   ← project metadata
        └── logs/
```

## File Naming

- Task files: `kebab-case-title.md` derived from the task title
- IDs: `{type}-{YYYYMMDD}-{3-digit-seq}` where type is `todo`, `recurring`, or `project`
  - Sequence: scan existing files in the folder, find the highest seq for today's date, increment
- Log files: `YYYY-MM.md` (current month)
- Project folders: `kebab-case/`

## Frontmatter Schemas

### Todo (`Tasks/Todos/<name>.md`)

```yaml
---
id: todo-20260304-001
title: Return Amazon package
status: open          # open | done | cancelled
bucket: next          # now | next | someday
created: 2026-03-04
due: 2026-03-08       # optional
priority: medium      # optional: low | medium | high
depends_on: []        # list of task ids this is blocked by
tags: []
---
```

**Bucket semantics:**
- `now` — actively working on, or due this week
- `next` — committed, no hard date (DEFAULT for new todos)
- `someday` — nice-to-have, no real commitment

### Recurring (`Tasks/Recurring/<name>.md`)

```yaml
---
id: recurring-20260304-001
title: Change AC filter
status: active        # active | paused | retired
created: 2026-03-04
recurrence: every 6 months
next_due: 2026-09-01
baseline: 2026-09-01  # updated when snooze resets baseline
tags: []
---
```

**Recurrence examples:** `every 6 months`, `every year`, `every 3 months`, `every week`, `every 2 weeks`

### Project metadata (`Tasks/Projects/<name>/_project.md`)

```yaml
---
id: project-20260304-001
title: My Side Project
status: active        # active | paused | archived
created: 2026-03-04
tags: []
---
```

### Project task (`Tasks/Projects/<name>/<task>.md`)

Same as Todo schema, minus `project` field (implicit from folder location).

## Log Format

Each bucket's `logs/YYYY-MM.md` is append-only. Add a blank line between entries.

```markdown
## 2026-03-04T14:32 | todo-20260304-001 | created
Title: Return Amazon package
Bucket: next
Due: 2026-03-08

## 2026-03-04T15:00 | todo-20260304-001 | completed
Title: Return Amazon package
Notes: Dropped off at UPS

## 2026-03-04T16:00 | recurring-20260304-001 | snoozed
Title: Change AC filter
Snoozed until: 2026-09-15 (+14 days)
Baseline reset: yes

## 2026-03-04T17:00 | todo-20260304-002 | cancelled
Title: Do laundry
Reason: (none given)
```

Always append to the current month's log file for the relevant bucket (Todos, Recurring, or the specific project).

## Operations

### Creating a todo

1. Determine bucket from user's language:
   - "someday", "nice to have", "maybe" → `someday`
   - "when I get a chance", no urgency → `next` (default)
   - "this week", "urgent", "now" → `now`
2. Generate id by scanning `Tasks/Todos/` for today's date, find next seq
3. Write `Tasks/Todos/<kebab-title>.md` with frontmatter
4. Append `created` entry to `Tasks/Todos/logs/<YYYY-MM>.md`

### Listing todos

Read all `.md` files in `Tasks/Todos/` (not `logs/`), parse frontmatter, filter by requested criteria:
- `status: open` (default — exclude done/cancelled)
- bucket filter if specified
- due date filter if specified
- tag filter if specified

Sort: `now` first, then `next`, then `someday`; within each bucket, sort by `due` (nulls last), then `priority`.

### Completing a todo

1. Read the task file, update `status: done`
2. Append `completed` entry to the relevant `logs/<YYYY-MM>.md`

### Cancelling a todo

1. Read the task file, update `status: cancelled`
2. Append `cancelled` entry to the relevant `logs/<YYYY-MM>.md`

### Creating a recurring task

1. Parse recurrence rule from natural language
2. Calculate `next_due` from today + recurrence period
3. Set `baseline` = `next_due`
4. Write `Tasks/Recurring/<kebab-title>.md`
5. Append `created` entry to `Tasks/Recurring/logs/<YYYY-MM>.md`

### Listing recurring tasks

Read all `.md` files in `Tasks/Recurring/` (not `logs/`), filter by `status: active`. Sort by `next_due`.

For "what's due?" queries: include recurring tasks where `next_due` is within the requested window (default: today + 7 days).

### Completing a recurring occurrence

1. Read the file
2. Calculate new `next_due` = today + recurrence period
3. Update `baseline` = new `next_due`
4. Write updated file
5. Append `completed` entry to `Tasks/Recurring/logs/<YYYY-MM>.md`

### Snoozing a recurring task

User says: "snooze X by N days/weeks" or "push X to <date>"

**Default behavior (baseline reset):**
1. Calculate new `next_due`
2. Set `baseline` = new `next_due`
3. Append snooze log entry with `Baseline reset: yes`

**Override (no baseline reset):** User says "snooze but keep schedule" or "don't reset baseline"
1. Update only `next_due`
2. Leave `baseline` unchanged
3. Append snooze log entry with `Baseline reset: no`

### Creating a project

1. Generate project id
2. Create folder `Tasks/Projects/<kebab-name>/`
3. Create `Tasks/Projects/<kebab-name>/logs/` subfolder
4. Write `_project.md` with frontmatter
5. No log entry needed for project creation

### Adding a task to a project

Same as creating a todo, but write to `Tasks/Projects/<project-name>/<kebab-title>.md` and log to `Tasks/Projects/<project-name>/logs/<YYYY-MM>.md`.

### Listing project tasks

Read all `.md` files in `Tasks/Projects/<name>/` excluding `_project.md` and `logs/`. Filter/sort same as todos.

For "what's blocked?" — filter tasks where `depends_on` is non-empty and any listed id has `status: open`.

### Renaming/moving a project or task file

Use Obsidian CLI to preserve wiki-links:

```bash
obsidian move file="Tasks/Projects/old-name" destination="Tasks/Projects/new-name"
```

If Obsidian is not running, warn the user that wiki-links will not be updated and ask if they want to proceed with a direct file rename.

### Viewing task history

Read the relevant `logs/` files. For a specific task, grep for its id across all log files in that bucket.

To search across all logs:
```bash
obsidian search query="<task-id>"
```

Or read log files directly if Obsidian is not running.

## Important Rules

- Always write the log entry AFTER successfully writing/updating the task file
- Never modify log files except to append
- Task ids are permanent — never change them after creation
- When asked about a task by name (not id), fuzzy-match on `title` field
- If vault root is unknown, ask: "What's the path to your Obsidian vault?"
- All dates in ISO format: `YYYY-MM-DD`
- All timestamps in log entries: `YYYY-MM-DDTHH:MM` (local time)
````

**Step 2: Register the skill**

Add `skills/tasks.md` to your Claude Code skills configuration. In `~/.claude/settings.json` (or the project-local `.claude/settings.json`), add the skill path. Alternatively, copy the file to `~/.claude/skills/tasks.md` if that's where your skills live.

Check how other skills in this repo are registered and follow the same pattern.

**Step 3: Commit**

```bash
git add skills/tasks.md
git commit -m "feat: add Tasks skill for task management operations"
```

---

### Task 3: Smoke test — basic todo lifecycle

This is a manual verification task. Set your vault path, then test each operation via Claude Code with the Tasks skill active.

**Setup:**
```bash
./scripts/init-tasks-vault.sh ~/path/to/your/vault
```

**Test 1 — Create a todo:**
> "Add todo: return Amazon package by this Friday"

Expected: `Tasks/Todos/return-amazon-package.md` created with `status: open`, `bucket: next`, `due: <this Friday's date>`. Log entry in `Tasks/Todos/logs/<YYYY-MM>.md` with `created` event.

**Test 2 — Create a someday todo:**
> "Add to my someday list: learn to play piano"

Expected: `Tasks/Todos/learn-to-play-piano.md` with `bucket: someday`, no `due`.

**Test 3 — List open todos:**
> "What are my open todos?"

Expected: Both tasks listed, `next` before `someday`.

**Test 4 — Complete a todo:**
> "Mark return Amazon package as done"

Expected: `status: done` in the file. Log entry with `completed` event and timestamp.

**Test 5 — Query doesn't show completed:**
> "What are my open todos?"

Expected: Only `learn-to-play-piano` shown.

**Commit if all pass:**
```bash
git add -A
git commit -m "test: verify basic todo lifecycle works"
```

---

### Task 4: Smoke test — recurring task operations

**Test 1 — Create recurring:**
> "Add recurring reminder: change AC filter every 6 months"

Expected: `Tasks/Recurring/change-ac-filter.md` with `next_due` ~6 months from today, `baseline` = `next_due`.

**Test 2 — List recurring:**
> "Show my recurring reminders"

Expected: AC filter task listed with next due date.

**Test 3 — Snooze with baseline reset (default):**
> "Snooze change AC filter by 2 weeks"

Expected: `next_due` +14 days, `baseline` updated to same value. Log entry with `Baseline reset: yes`.

**Test 4 — Snooze without baseline reset:**
> "Snooze change AC filter by 1 week, don't reset the baseline"

Expected: Only `next_due` changes. `baseline` unchanged. Log entry with `Baseline reset: no`.

**Test 5 — View history:**
> "Show me the history of the AC filter task"

Expected: Log entries showing the two snooze events.

---

### Task 5: Smoke test — project operations

**Test 1 — Create project:**
> "Create a new project called jarvis"

Expected: `Tasks/Projects/jarvis/` folder, `_project.md` with `status: active`.

**Test 2 — Add task to project:**
> "Add task to jarvis: implement tasks skill"

Expected: `Tasks/Projects/jarvis/implement-tasks-skill.md` created. Log entry in `Tasks/Projects/jarvis/logs/`.

**Test 3 — Add dependent task:**
> "Add task to jarvis: write tests for tasks skill, depends on implement-tasks-skill"

Expected: Task file with `depends_on: [<id of implement-tasks-skill task>]`.

**Test 4 — List project tasks:**
> "What are the open tasks in jarvis?"

Expected: Both tasks listed.

**Test 5 — Show blocked tasks:**
> "What's blocked in jarvis?"

Expected: `write-tests-for-tasks-skill` shown as blocked (depends on open task).

---

### Task 6: Save vault path for the session

Add a note in the skill or a config file so Claude remembers the vault path across sessions.

**Files:**
- Create: `.claude/tasks-config.md` (project-local config, gitignored if personal)

```markdown
# Tasks Config

vault_path: /Users/yourname/path/to/vault
```

Update the Tasks skill to check this file first before asking the user for the vault path.

**Step 1: Add to `.gitignore` (it's personal)**

```bash
echo ".claude/tasks-config.md" >> .gitignore
```

**Step 2: Update skill to read config**

Add to the Tasks skill's "Vault Root" section:

> First, check if `.claude/tasks-config.md` exists in the jarvis project root. If it does, read `vault_path` from it. If it doesn't exist, ask the user for the path and offer to save it to that file.

**Step 3: Commit**

```bash
git add skills/tasks.md .gitignore
git commit -m "feat: persist vault path in tasks config"
```
