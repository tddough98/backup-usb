#!/usr/bin/env bash
set -euo pipefail

PLIST_NAME="com.djbackup.plist"
LAUNCH_AGENTS="$HOME/Library/LaunchAgents"

echo "=== DJ Backup Uninstaller ==="

if launchctl bootout "gui/$(id -u)/com.djbackup" 2>/dev/null; then
    echo "✓ LaunchAgent unloaded"
else
    echo "  LaunchAgent was not loaded"
fi

if [ -f "$LAUNCH_AGENTS/$PLIST_NAME" ]; then
    rm "$LAUNCH_AGENTS/$PLIST_NAME"
    echo "✓ Plist removed from $LAUNCH_AGENTS"
else
    echo "  Plist not found (already removed?)"
fi

echo ""
echo "Uninstall complete. Your backups and iCloud data are untouched."
echo "To reinstall: ./scripts/install.sh"
