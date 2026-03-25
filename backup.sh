#!/usr/bin/env bash
set -euo pipefail

# ── Resolve project root and load config ─────────────────
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONF="$PROJECT_DIR/config/backup.conf"

if [ ! -f "$CONF" ]; then
    echo "ERROR: Config not found at $CONF"
    echo "Run: cp config/backup.conf.example config/backup.conf"
    exit 1
fi

# shellcheck source=../config/backup.conf.example
source "$CONF"

# ── Derived paths ────────────────────────────────────────
SOURCE="/Volumes/$SOURCE_VOLUME"
BACKUP_USB="/Volumes/$BACKUP_VOLUME"
TRAKTOR_PATH="$SOURCE/$TRAKTOR_DIR"
ICLOUD_BASE="$HOME/Library/Mobile Documents/com~apple~CloudDocs"
ICLOUD_DEST="$ICLOUD_BASE/$ICLOUD_SUBFOLDER"
TIMESTAMP=$(date +"%Y-%m-%d %H:%M:%S")

# ── Helpers ──────────────────────────────────────────────
log() {
    echo "[$TIMESTAMP] $1" | tee -a "$LOG_FILE"
}

notify() {
    if [ "${NOTIFY:-false}" = true ]; then
        osascript -e "display notification \"$1\" with title \"DJ Backup\"" 2>/dev/null || true
    fi
}

rotate_log() {
    if [ -f "$LOG_FILE" ]; then
        local size
        size=$(stat -f%z "$LOG_FILE" 2>/dev/null || echo 0)
        if [ "$size" -gt "${LOG_MAX_BYTES:-1048576}" ]; then
            mv "$LOG_FILE" "${LOG_FILE}.old"
            log "Log rotated."
        fi
    fi
}

# Convert colon-separated excludes to rsync --exclude flags
build_excludes() {
    local excludes_str="$1"
    local flags=""
    IFS=':' read -ra parts <<< "$excludes_str"
    for part in "${parts[@]}"; do
        flags="$flags --exclude=$part"
    done
    echo "$flags"
}

# ── Pre-flight checks ───────────────────────────────────
rotate_log
log "=== Backup run started ==="

if [ ! -d "$SOURCE" ]; then
    log "ERROR: Source drive $SOURCE not mounted. Aborting."
    exit 1
fi

if [ ! -d "$ICLOUD_BASE" ]; then
    log "ERROR: iCloud Drive not found at $ICLOUD_BASE. Is iCloud enabled?"
    exit 1
fi

# ── Step 1: Git version the NML ─────────────────────────
if [ "${GIT_ENABLED:-false}" = true ] && [ -d "$TRAKTOR_PATH" ]; then
    if [ -d "$TRAKTOR_PATH/.git" ]; then
        cd "$TRAKTOR_PATH"
        git add -A 2>/dev/null
        if git diff --cached --quiet 2>/dev/null; then
            log "Git: No changes to commit."
        else
            git commit -m "auto-backup $TIMESTAMP" 2>/dev/null
            log "Git: Committed changes."
        fi
    else
        log "Git: No repo found in $TRAKTOR_PATH. Run init-traktor-git.sh first."
    fi
fi

# ── Step 2: Sync to iCloud ──────────────────────────────
mkdir -p "$ICLOUD_DEST"

ICLOUD_EXCLUDES=$(build_excludes "${EXCLUDE_FROM_ICLOUD:-}")
DELETE_FLAG=""
if [ "${RSYNC_DELETE:-true}" = true ]; then
    DELETE_FLAG="--delete"
fi

log "Syncing to iCloud: $SOURCE → $ICLOUD_DEST"
# shellcheck disable=SC2086
rsync -av $DELETE_FLAG \
    $ICLOUD_EXCLUDES \
    ${RSYNC_EXTRA_FLAGS:-} \
    "$SOURCE/" "$ICLOUD_DEST/" >> "$LOG_FILE" 2>&1

log "iCloud sync complete."

# ── Step 3: Sync to backup USB ──────────────────────────
if [ -d "$BACKUP_USB" ]; then
    USB_EXCLUDES=$(build_excludes "${EXCLUDE_FROM_USB:-}")

    log "Syncing to backup USB: $SOURCE → $BACKUP_USB"
    # shellcheck disable=SC2086
    rsync -av $DELETE_FLAG \
        $USB_EXCLUDES \
        ${RSYNC_EXTRA_FLAGS:-} \
        "$SOURCE/" "$BACKUP_USB/" >> "$LOG_FILE" 2>&1

    log "USB backup sync complete."
else
    log "Backup USB ($BACKUP_USB) not mounted. Skipping."
fi

# ── Done ─────────────────────────────────────────────────
log "=== Backup run finished ==="
notify "Backup complete ✓"
