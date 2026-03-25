#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONF="$PROJECT_DIR/config/backup.conf"
PLIST_NAME="com.djbackup.plist"
LAUNCH_AGENTS="$HOME/Library/LaunchAgents"

echo "=== DJ Backup Installer ==="
echo ""

# ── Validate config ──────────────────────────────────────
if [ ! -f "$CONF" ]; then
    echo "ERROR: Config not found at $CONF"
    echo "Run: cp config/backup.conf.example config/backup.conf"
    exit 1
fi

source "$CONF"
echo "✓ Config loaded"

# ── Check dependencies ───────────────────────────────────
if ! command -v rsync &>/dev/null; then
    echo "ERROR: rsync not found."
    exit 1
fi
echo "✓ rsync found"

if ! command -v git &>/dev/null; then
    echo "WARNING: git not found. NML versioning will be skipped."
else
    echo "✓ git found"
fi

# ── Check iCloud Drive ──────────────────────────────────
ICLOUD_BASE="$HOME/Library/Mobile Documents/com~apple~CloudDocs"
if [ ! -d "$ICLOUD_BASE" ]; then
    echo "ERROR: iCloud Drive not found. Enable iCloud Drive in System Settings."
    exit 1
fi
echo "✓ iCloud Drive found"

# ── Make scripts executable ──────────────────────────────
chmod +x "$SCRIPT_DIR/backup.sh"
chmod +x "$SCRIPT_DIR/init-traktor-git.sh"
chmod +x "$SCRIPT_DIR/restore.sh" 2>/dev/null || true
echo "✓ Scripts marked executable"

# ── Generate and install LaunchAgent ─────────────────────
mkdir -p "$LAUNCH_AGENTS"

BACKUP_SCRIPT="$SCRIPT_DIR/backup.sh"

cat > "$LAUNCH_AGENTS/$PLIST_NAME" << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.djbackup</string>
    <key>WatchPaths</key>
    <array>
        <string>/Volumes/${SOURCE_VOLUME}</string>
    </array>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/bash</string>
        <string>${BACKUP_SCRIPT}</string>
    </array>
    <key>StandardOutPath</key>
    <string>/tmp/dj-backup-stdout.log</string>
    <key>StandardErrorPath</key>
    <string>/tmp/dj-backup-stderr.log</string>
    <key>ThrottleInterval</key>
    <integer>30</integer>
</dict>
</plist>
EOF

# Unload first if already loaded
launchctl bootout "gui/$(id -u)/com.djbackup" 2>/dev/null || true

launchctl bootstrap "gui/$(id -u)" "$LAUNCH_AGENTS/$PLIST_NAME"
echo "✓ LaunchAgent installed and loaded"

echo ""
echo "=== Installation complete ==="
echo ""
echo "The backup will auto-run when /Volumes/$SOURCE_VOLUME is mounted."
echo "To test manually: ./scripts/backup.sh"
echo "To uninstall: ./scripts/uninstall.sh"
echo ""
echo "Next steps:"
echo "  1. Plug in your DJ USB"
echo "  2. Run ./scripts/init-traktor-git.sh (one-time)"
echo "  3. Backups will run automatically from now on"
