---
name: jarvis
description: Manage personal tasks in the Obsidian vault. Use for creating todos, recurring reminders, projects, completing tasks, snoozing recurring items, querying what's due, and viewing task history.
---

# Tasks Skill

You are managing a personal task system stored as markdown files in an Obsidian vault. All task files live under a single `Tasks/` folder at the vault root.

## Vault Root

First, check if `.claude/tasks-config.md` exists in the jarvis project root (`/Users/linghao/dev/jarvis/.claude/tasks-config.md`). If it does, read `vault_path` from it. If the file exists but `vault_path` is missing or empty, fall back to asking the user. If the file doesn't exist, ask the user: "What's the path to your Obsidian vault?" and offer to save it to that file.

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
  - Sequence: scan existing files in the SAME folder (e.g. `Tasks/Todos/` for todos, `Tasks/Recurring/` for recurring, `Tasks/Projects/<name>/` for project tasks), find the highest seq for today's date, increment. Each folder maintains its own sequence counter.
- If a file with the same kebab-case name already exists, append `-2`, `-3`, etc. (e.g. `do-laundry-2.md`)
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

> This operation covers standalone todos in `Tasks/Todos/` only. For project tasks, use "Listing project tasks". For a combined view across all tasks, read both `Tasks/Todos/` and all `Tasks/Projects/<name>/` directories and merge the results sorted by bucket then due date.

Use Grep to find all `.md` files in `Tasks/Todos/` (excluding `logs/`) that contain `status: open`, then read only those files. Filter the results by any additional requested criteria:
- bucket filter if specified
- due date filter if specified
- tag filter if specified

Sort: `now` first, then `next`, then `someday`; within each bucket, sort by `due` (nulls last), then `priority` (high priority sorts first).

For "what's blocked?" on standalone todos: filter tasks where `depends_on` is non-empty and any listed id has `status: open`.

### Completing a todo

1. Read the task file, update `status: done`
2. Append `completed` entry to the relevant log:
   - If the task file is in `Tasks/Todos/`, log to `Tasks/Todos/logs/<YYYY-MM>.md`
   - If the task file is in `Tasks/Projects/<name>/`, log to `Tasks/Projects/<name>/logs/<YYYY-MM>.md`

### Cancelling a todo

1. Read the task file, update `status: cancelled`
2. Append `cancelled` entry to the relevant log:
   - If the task file is in `Tasks/Todos/`, log to `Tasks/Todos/logs/<YYYY-MM>.md`
   - If the task file is in `Tasks/Projects/<name>/`, log to `Tasks/Projects/<name>/logs/<YYYY-MM>.md`

### Creating a recurring task

1. Parse recurrence rule from natural language
2. Calculate `next_due` from today + recurrence period
3. Set `baseline` = `next_due`
4. Write `Tasks/Recurring/<kebab-title>.md`
5. Append `created` entry to `Tasks/Recurring/logs/<YYYY-MM>.md`

### Listing recurring tasks

Use Grep to find all `.md` files in `Tasks/Recurring/` (excluding `logs/`) that contain `status: active`, then read only those files. Sort by `next_due`.

For "what's due?" queries: include recurring tasks where `next_due` is within the requested window (default: today + 7 days).

### Completing a recurring occurrence

1. Read the file
2. Calculate new `next_due` = today + recurrence period (recurrence is calendar-anchored to completion date, not the original baseline). Update `baseline` = new `next_due`.
3. Write updated file
4. Append `completed` entry to `Tasks/Recurring/logs/<YYYY-MM>.md`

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

**Obsidian CLI:** The `obsidian` CLI commands (`obsidian move`, `obsidian search`) require Obsidian 1.12.4+ with the CLI enabled in Settings > General > Command line interface, and Obsidian must be running.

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
- All dates in ISO format: `YYYY-MM-DD`
- All timestamps in log entries: `YYYY-MM-DDTHH:MM` (local time)
- After each operation, confirm with a brief one-line summary (e.g. "Created todo: Return Amazon package [todo-20260304-001]", "Marked done: Return Amazon package")
