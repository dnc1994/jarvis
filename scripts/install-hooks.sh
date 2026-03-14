#!/bin/sh
# Install git hooks for this repo.
# Run once after cloning: ./scripts/install-hooks.sh

set -e

HOOK=.git/hooks/post-commit

cat > "$HOOK" <<'EOF'
#!/bin/sh
if git diff --name-only HEAD~1 HEAD 2>/dev/null | grep -q "^skills/jarvis.md$"; then
  cp skills/jarvis.md ~/.claude/skills/jarvis/SKILL.md
  echo "Synced skills/jarvis.md → ~/.claude/skills/jarvis/SKILL.md"
fi
EOF

chmod +x "$HOOK"
echo "Installed post-commit hook: syncs skills/jarvis.md to ~/.claude/skills/jarvis/SKILL.md on commit."
