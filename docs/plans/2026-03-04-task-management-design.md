# Task Management System Design

**Date:** 2026-03-04
**Status:** Approved

## Overview

A personal task management system that lives inside an Obsidian vault. The primary interface is Claude Code (user-initiated agentic interaction). All tasks are stored as plain markdown files with YAML frontmatter, making them fully readable and editable in Obsidian without any plugins. A Claude Code skill encodes all conventions and handles natural-language task operations.

## Architecture

**Primary interface:** Claude Code with a dedicated skill (`Tasks`)
**Storage:** Markdown files with YAML frontmatter in a self-contained `Tasks/` folder
**File operations:** Direct file I/O for creates/updates/log appends; Obsidian CLI for move/rename (preserves wiki-links) and vault-wide search
**Future:** Cron-driven proactive reminders, Obsidian plugin for GUI views

## Folder Structure

```
Tasks/
├── Todos/
│   ├── return-amazon-package.md
│   ├── do-laundry.md
│   └── logs/
│       ├── 2026-02.md          # append-only, sharded by month
│       └── 2026-03.md
├── Recurring/
│   ├── change-ac-filter.md
│   ├── prepare-tax-returns.md
│   └── logs/
│       └── 2026-03.md
└── Projects/
    ├── my-side-project/
    │   ├── _project.md         # project metadata
    │   ├── add-auth-flow.md
    │   ├── fix-login-bug.md
    │   └── logs/
    │       └── 2026-03.md
    └── another-project/
        └── ...
```

- All task-related files live under one top-level `Tasks/` folder in the vault root
- Each bucket (Todos, Recurring, each Project) has its own `logs/` subfolder
- Log files are sharded by month (`YYYY-MM.md`) to keep them manageable
- Project metadata lives in `_project.md` at the project folder root

## Task File Schemas

### Regular Todo

```yaml
---
id: todo-20260304-001
title: Return Amazon package
status: open          # open | done | cancelled
bucket: next          # now | next | someday
created: 2026-03-04
due: 2026-03-08       # optional
priority: high        # optional: low | medium | high
project:              # optional: project folder name (for cross-referencing)
depends_on: []        # list of task ids this task is blocked by
tags: [errands]
---

Optional freeform notes about the task.
```

**Bucket semantics:**
- `now` — actively working on, or due this week
- `next` — committed, do when capacity allows (default for new todos)
- `someday` — nice-to-have, no real commitment; may have a soft due date

### Recurring Reminder

```yaml
---
id: recurring-20260304-001
title: Change AC filter
status: active        # active | paused | retired
created: 2026-03-04
recurrence: every 6 months
next_due: 2026-09-01
baseline: 2026-09-01  # tracks rhythm anchor; updated when baseline is reset
tags: [home]
---

Optional notes (e.g. filter model number, where to buy).
```

### Project Metadata (`_project.md`)

```yaml
---
id: project-20260304-001
title: My Side Project
status: active        # active | paused | archived
created: 2026-03-04
description: Brief description of the project
tags: [software]
---

Longer project description, goals, links, etc.
```

### Project Task

Same schema as a regular todo, but lives in `Projects/<name>/` and omits the `project` field (implicit from location).

## Log Format

Logs are append-only markdown files in `logs/YYYY-MM.md`. Each entry is a level-2 heading with a timestamp, task id, and event type, followed by relevant fields.

**Completion:**
```markdown
## 2026-03-04T14:32 | todo-20260304-001 | completed
Title: Return Amazon package
Notes: Dropped off at UPS store on Main St
```

**Snooze (recurring):**
```markdown
## 2026-03-04T15:00 | recurring-20260304-001 | snoozed
Title: Change AC filter
Snoozed until: 2026-09-15 (+14 days)
Baseline reset: yes
```

**Created:**
```markdown
## 2026-03-04T10:00 | todo-20260304-002 | created
Title: Do laundry
Bucket: someday
```

**Cancelled:**
```markdown
## 2026-03-04T16:00 | todo-20260304-001 | cancelled
Title: Return Amazon package
Reason: Kept the item
```

## Recurring Task Snooze Behavior

When a recurring task is snoozed:
- **Default:** Reset the baseline. All future recurrences calculated from the snoozed date.
  e.g. "change filter" every 6 months, snoozed by 2 weeks → next due +2 weeks, then 6 months after that.
- **Override:** User can say "snooze but don't reset baseline" → only `next_due` shifts; `baseline` stays, future recurrences resume original rhythm.

## Claude Skill: Operations Reference

The skill encodes all conventions above and handles these natural-language operations:

| User says | Claude does |
|---|---|
| "add todo: return package by Friday" | Write new `.md` to `Todos/`, log `created` |
| "add this to my someday list: learn piano" | Write todo with `bucket: someday` |
| "what should I work on?" | List `now` bucket + overdue `next` todos |
| "what's due this week?" | List todos/recurring with `due` or `next_due` ≤ 7 days |
| "show my someday list" | List all todos with `bucket: someday` |
| "mark return-package done" | Update `status: done`, append completed log entry |
| "snooze AC filter by 2 weeks" | Update `next_due` + `baseline`, log snooze (baseline reset: yes) |
| "snooze AC filter by 2 weeks, keep schedule" | Update only `next_due`, log snooze (baseline reset: no) |
| "new project: jarvis" | Create `Projects/jarvis/`, write `_project.md` |
| "add task to jarvis: add auth, depends on setup-db" | Write task with `depends_on: [setup-db-id]` |
| "what's blocked in jarvis?" | List project tasks with non-empty `depends_on` where deps not done |
| "rename project jarvis to personal-ai" | `obsidian move Projects/jarvis → Projects/personal-ai` |
| "show history of AC filter" | Search `Recurring/logs/` for entries matching that task id |
| "what tasks did I complete in February?" | Search `*/logs/2026-02.md` for `completed` entries |

## File Naming Convention

- Task files: `kebab-case-title.md` (e.g. `return-amazon-package.md`)
- IDs: `{type}-{YYYYMMDD}-{3-digit-seq}` (e.g. `todo-20260304-001`)
- Log files: `YYYY-MM.md`
- Project folder: `kebab-case-name/`

## Obsidian CLI Usage

The Obsidian CLI (official, ships with Obsidian 1.12.4+, requires Catalyst license) is used for:
- **Move/rename** files and folders → automatically updates all wiki-links in the vault
- **Vault-wide search** → faster than reading individual files when querying across all tasks

All other operations (create, read, update frontmatter, append to logs) use direct file I/O.

## Future Extensions

- **Cron job:** Daily script that reads recurring tasks and writes a digest note or sends a notification when items are due
- **Obsidian plugin:** GUI board view (kanban-style) reading directly from the same markdown files — no schema changes needed
- **MCP server:** If query performance becomes a bottleneck at scale, extract an MCP server with an indexed task store; same file format, same skill, just a faster query layer underneath
