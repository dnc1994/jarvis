# Jarvis

A personal task management system for [Claude Code](https://claude.ai/claude-code) that stores tasks as markdown files in an Obsidian vault.

## What It Does

Jarvis is a Claude Code skill that lets you manage todos, recurring reminders, and projects by talking to Claude in natural language. All data lives as plain markdown files in your Obsidian vault — no databases, no external services.

```
/jarvis todo: finish tax return by end of this week
/jarvis what's due this week?
/jarvis done: tax return
/jarvis recurring: change AC filter every 6 months
/jarvis snooze AC filter by 2 weeks
```

## Features

- **Todos** — one-off tasks with buckets (`now` / `next` / `someday`), due dates, priorities, and dependencies
- **Recurring reminders** — calendar-anchored recurrence with smart snooze (resets baseline or keeps schedule)
- **Projects** — group related tasks under a project folder
- **Append-only logs** — every create/complete/cancel/snooze is logged to monthly log files
- **Plain markdown** — all files are readable in Obsidian with no plugins required

## Vault Structure

```
Tasks/
├── Todos/
│   ├── tax-return.md
│   └── logs/
│       └── 2026-03.md
├── Recurring/
│   ├── change-ac-filter.md
│   └── logs/
└── Projects/
    └── my-project/
        ├── _project.md
        ├── some-task.md
        └── logs/
```

## Setup

### 1. Install the skill

Copy `skills/jarvis.md` into your Claude Code skills directory:

```bash
cp skills/jarvis.md ~/.claude/skills/jarvis.md
```

Or if you use a plugin-managed skills directory, place it there.

### 2. Initialize your vault

Run the init script with the path to your Obsidian vault:

```bash
./scripts/init-tasks-vault.sh /path/to/your/obsidian/vault
```

This creates the `Tasks/` folder structure and prints the permissions to add to `~/.claude/settings.json`.

### 3. Configure vault path

Create `.claude/tasks-config.md` in this repo:

```markdown
# Tasks Config

vault_path: /path/to/your/obsidian/vault
```

### 4. Add permissions to `~/.claude/settings.json`

Add the following to your `permissions.allow` array (replacing the vault path):

```json
"Read(/your/vault/Tasks/**)",
"Write(/your/vault/Tasks/**)",
"Edit(/your/vault/Tasks/**)",
"Glob(/your/vault/**)",
"Grep(/your/vault/Tasks/**)",
"Bash(find /your/vault/Tasks*)",
"Bash(ls /your/vault/Tasks*)",
"Bash(mkdir -p /your/vault/Tasks*)"
```

These allow the skill to read and write task files without permission prompts.

## Usage

Invoke with `/jarvis` followed by a natural language instruction:

| Command | Example |
|---|---|
| Create todo | `/jarvis todo: call dentist` |
| Create todo with due date | `/jarvis todo: submit report by Friday` |
| Create someday todo | `/jarvis someday: learn Rust` |
| List todos | `/jarvis what's on my list?` |
| Complete todo | `/jarvis done: call dentist` |
| Cancel todo | `/jarvis cancel: call dentist` |
| Create recurring | `/jarvis recurring: review finances every month` |
| List recurring | `/jarvis what recurring tasks are coming up?` |
| Snooze recurring | `/jarvis snooze finances by 2 weeks` |
| Create project | `/jarvis new project: Home Renovation` |
| Add project task | `/jarvis add to Home Renovation: get contractor quotes` |

## Task Schema

Each todo is a markdown file with YAML frontmatter:

```yaml
---
id: todo-20260304-001
title: Tax Return
status: open          # open | done | cancelled
bucket: now           # now | next | someday
created: 2026-03-04
due: 2026-03-07
priority: medium      # low | medium | high
depends_on: []
tags: []
---
```

**Bucket semantics:**
- `now` — actively working on, or due this week
- `next` — committed, no hard date (default)
- `someday` — nice-to-have, no commitment

## Development

After cloning, install the git hooks:

```bash
./scripts/install-hooks.sh
```

This sets up a `post-commit` hook that automatically syncs `skills/jarvis.md` to `~/.claude/skills/jarvis/SKILL.md` whenever that file is part of a commit.

## Requirements

- [Claude Code](https://claude.ai/claude-code)
- An [Obsidian](https://obsidian.md) vault (Obsidian itself doesn't need to be running for most operations)
- Obsidian 1.12.4+ with CLI enabled for rename/move operations that preserve wiki-links
