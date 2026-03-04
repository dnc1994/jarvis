#!/usr/bin/env bash
# Usage: ./scripts/init-tasks-vault.sh /path/to/obsidian/vault
set -euo pipefail

VAULT="${1:?Usage: $0 <vault-path>}"
[[ -d "$VAULT" ]] || { echo "Error: vault path does not exist: $VAULT" >&2; exit 1; }
TASKS="$VAULT/Tasks"

mkdir -p "$TASKS/Todos/logs" "$TASKS/Recurring/logs" "$TASKS/Projects"

echo "Tasks folder initialized at $TASKS"
echo ""
echo "Next: add these permissions to ~/.claude/settings.json"
echo "so the jarvis skill can read/write task files without prompting:"
echo ""
echo '  "permissions": {'
echo '    "allow": ['
echo "      \"Read($VAULT/Tasks/**)\","
echo "      \"Write($VAULT/Tasks/**)\","
echo "      \"Edit($VAULT/Tasks/**)\","
echo "      \"Glob($VAULT/**)\","
echo "      \"Grep($VAULT/Tasks/**)\","
echo "      \"Bash(find $VAULT/Tasks*)\","
echo "      \"Bash(ls $VAULT/Tasks*)\","
echo "      \"Bash(mkdir -p $VAULT/Tasks*)\""
echo '    ]'
echo '  }'
echo ""
echo "If permissions already exist in your settings.json, merge the allow array."
