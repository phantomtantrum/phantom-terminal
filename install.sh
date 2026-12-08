#!/bin/sh
# phäntom tërminal — installer
# adds one line to ~/.zshrc that loads phantom.zsh from this folder (a backup is made first)

set -e
DIR=$(cd "$(dirname "$0")" && pwd)
ZRC="$HOME/.zshrc"
LINE="source \"$DIR/phantom.zsh\""

if [ -f "$ZRC" ]; then
  BACKUP="$ZRC.before-phantom-$(date +%Y%m%d-%H%M%S)"
  cp "$ZRC" "$BACKUP"
  echo "✓ backup: $BACKUP"
fi

if grep -qF "$DIR/phantom.zsh" "$ZRC" 2>/dev/null; then
  echo "✓ already installed"
else
  printf '\n# phäntom tërminal\n%s\n' "$LINE" >> "$ZRC"
  echo "✓ added to ~/.zshrc: $LINE"
fi

echo ""
echo "Open a new Terminal window."
echo "If your ~/.zshrc still has older copy-pasted versions of these blocks, remove them"
echo "so nothing runs twice — your backup is above."
