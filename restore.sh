#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONF="$PROJECT_DIR/config/backup.conf"

if [ ! -f "$CONF" ]; then
    echo "ERROR: Config not found at $CONF"
    exit 1
fi

source "$CONF"

ICLOUD_BASE="$HOME/Library/Mobile Documents/com~apple~CloudDocs"
ICLOUD_SRC="$ICLOUD_BASE/$ICLOUD_SUBFOLDER"
BACKUP_USB_SRC="/Volumes/$BACKUP_VOLUME"

# ── Usage ────────────────────────────────────────────────
usage() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Restore DJ library from backup.

Options:
  --from <source>       Backup source: "icloud" or "usb" (required)
  --to <path>           Destination path (required)
  --nml-only            Restore only collection.nml (not audio files)
  --commit <hash>       Restore NML from a specific git commit (implies --nml-only)
  --dry-run             Show what would be copied without doing it
  --help                Show this help

Examples:
  $(basename "$0") --from icloud --to /Volumes/NEW_USB
  $(basename "$0") --from usb --to /Volumes/NEW_USB --dry-run
  $(basename "$0") --nml-only --commit abc123f --to /Volumes/USB_DJ
EOF
    exit 0
}

# ── Parse args ───────────────────────────────────────────
FROM=""
TO=""
NML_ONLY=false
COMMIT=""
DRY_RUN=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --from) FROM="$2"; shift 2 ;;
        --to) TO="$2"; shift 2 ;;
        --nml-only) NML_ONLY=true; shift ;;
        --commit) COMMIT="$2"; NML_ONLY=true; shift 2 ;;
        --dry-run) DRY_RUN=true; shift ;;
        --help) usage ;;
        *) echo "Unknown option: $1"; usage ;;
    esac
done

# ── Validate ─────────────────────────────────────────────
if [ -z "$TO" ]; then
    echo "ERROR: --to is required."
    usage
fi

if [ ! -d "$TO" ]; then
    echo "ERROR: Destination $TO does not exist."
    exit 1
fi

# ── Restore NML from git commit ─────────────────────────
if [ -n "$COMMIT" ]; then
    TRAKTOR_DEST="$TO/$TRAKTOR_DIR"
    if [ ! -d "$TRAKTOR_DEST/.git" ]; then
        echo "ERROR: No git repo at $TRAKTOR_DEST — can't restore by commit."
        exit 1
    fi

    echo "Restoring collection.nml from commit $COMMIT..."
    cd "$TRAKTOR_DEST"

    if $DRY_RUN; then
        echo "[dry-run] Would run: git show $COMMIT:collection.nml > collection.nml"
        git show "$COMMIT:collection.nml" | head -5
        echo "..."
    else
        git show "$COMMIT:collection.nml" > collection.nml
        echo "Done. NML restored to commit $COMMIT."
    fi
    exit 0
fi

# ── Determine source path ───────────────────────────────
if [ -z "$FROM" ]; then
    echo "ERROR: --from is required (icloud or usb)."
    usage
fi

case "$FROM" in
    icloud)
        SRC="$ICLOUD_SRC"
        if [ ! -d "$SRC" ]; then
            echo "ERROR: iCloud backup not found at $SRC"
            exit 1
        fi
        echo "Source: iCloud ($SRC)"
        ;;
    usb)
        SRC="$BACKUP_USB_SRC"
        if [ ! -d "$SRC" ]; then
            echo "ERROR: Backup USB not mounted at $SRC"
            exit 1
        fi
        echo "Source: Backup USB ($SRC)"
        ;;
    *)
        echo "ERROR: --from must be 'icloud' or 'usb'"
        exit 1
        ;;
esac

# ── Run restore ──────────────────────────────────────────
RSYNC_FLAGS="-av --progress"
if $DRY_RUN; then
    RSYNC_FLAGS="$RSYNC_FLAGS --dry-run"
fi

if $NML_ONLY; then
    NML_SRC="$SRC/$TRAKTOR_DIR/collection.nml"
    NML_DEST="$TO/$TRAKTOR_DIR/"

    if [ ! -f "$NML_SRC" ]; then
        echo "ERROR: collection.nml not found at $NML_SRC"
        exit 1
    fi

    mkdir -p "$NML_DEST"
    echo "Restoring collection.nml only..."
    # shellcheck disable=SC2086
    rsync $RSYNC_FLAGS "$NML_SRC" "$NML_DEST"
else
    echo "Restoring full library..."
    echo "  From: $SRC"
    echo "  To:   $TO"
    echo ""

    if ! $DRY_RUN; then
        read -rp "This will overwrite contents of $TO. Continue? [y/N] " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            echo "Aborted."
            exit 0
        fi
    fi

    # shellcheck disable=SC2086
    rsync $RSYNC_FLAGS "$SRC/" "$TO/"
fi

echo ""
echo "Restore complete."
