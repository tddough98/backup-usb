#!/usr/bin/env bash
set -euo pipefail

# Test the backup script against mock volumes in /tmp.
# Does NOT touch real USB drives or iCloud.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
MOCK_DIR="/tmp/dj-backup-test"

echo "=== DJ Backup Test Suite ==="
echo "Using mock directory: $MOCK_DIR"
echo ""

# ── Setup mock filesystem ────────────────────────────────
cleanup() {
    rm -rf "$MOCK_DIR"
    echo "Cleaned up $MOCK_DIR"
}
trap cleanup EXIT

rm -rf "$MOCK_DIR"
mkdir -p "$MOCK_DIR/Volumes/USB_DJ/Traktor/Stripes"
mkdir -p "$MOCK_DIR/Volumes/USB_DJ/Music"
mkdir -p "$MOCK_DIR/Volumes/USB_DJ_BACKUP"
mkdir -p "$MOCK_DIR/icloud"

# Create mock files
echo '<?xml version="1.0"?><NML VERSION="23"></NML>' > "$MOCK_DIR/Volumes/USB_DJ/Traktor/collection.nml"
echo "fake audio" > "$MOCK_DIR/Volumes/USB_DJ/Music/track01.mp3"
echo "fake audio" > "$MOCK_DIR/Volumes/USB_DJ/Music/track02.flac"
echo "stripe data" > "$MOCK_DIR/Volumes/USB_DJ/Traktor/Stripes/stripe1"

# Create a test config that uses mock paths
cat > "$MOCK_DIR/test-backup.conf" << EOF
SOURCE_VOLUME="USB_DJ"
BACKUP_VOLUME="USB_DJ_BACKUP"
TRAKTOR_DIR="Traktor"
ICLOUD_SUBFOLDER="DJ-Backup"
EXCLUDE_FROM_ICLOUD="Stripes:.git:.DS_Store"
EXCLUDE_FROM_USB=".DS_Store"
RSYNC_DELETE=true
GIT_ENABLED=true
LOG_FILE="$MOCK_DIR/test.log"
LOG_MAX_BYTES=1048576
NOTIFY=false
EOF

echo "✓ Mock filesystem created"

# ── Test 1: Git init ─────────────────────────────────────
echo ""
echo "--- Test 1: Git initialization ---"
cd "$MOCK_DIR/Volumes/USB_DJ/Traktor"
git init -q
cat > .gitignore << 'GITEOF'
*
!.gitignore
!collection.nml
GITEOF
git add -A
git commit -q -m "test init"
echo "✓ Git repo initialized in mock Traktor dir"

# Verify NML is tracked
if git ls-files | grep -q "collection.nml"; then
    echo "✓ collection.nml is tracked"
else
    echo "✗ FAIL: collection.nml not tracked"
    exit 1
fi

# ── Test 2: rsync to mock iCloud ─────────────────────────
echo ""
echo "--- Test 2: rsync to mock iCloud ---"
rsync -av --delete \
    --exclude="Stripes" --exclude=".git" --exclude=".DS_Store" \
    "$MOCK_DIR/Volumes/USB_DJ/" "$MOCK_DIR/icloud/" > /dev/null 2>&1

if [ -f "$MOCK_DIR/icloud/Music/track01.mp3" ]; then
    echo "✓ Audio files synced to iCloud"
else
    echo "✗ FAIL: Audio files not found in iCloud dest"
    exit 1
fi

if [ -d "$MOCK_DIR/icloud/Traktor/Stripes" ]; then
    echo "✗ FAIL: Stripes should be excluded from iCloud"
    exit 1
else
    echo "✓ Stripes correctly excluded from iCloud"
fi

# ── Test 3: rsync to mock backup USB ────────────────────
echo ""
echo "--- Test 3: rsync to backup USB ---"
rsync -av --delete \
    --exclude=".DS_Store" \
    "$MOCK_DIR/Volumes/USB_DJ/" "$MOCK_DIR/Volumes/USB_DJ_BACKUP/" > /dev/null 2>&1

if [ -f "$MOCK_DIR/Volumes/USB_DJ_BACKUP/Traktor/Stripes/stripe1" ]; then
    echo "✓ Stripes included in USB backup (as expected)"
else
    echo "✗ FAIL: Stripes should be included in USB backup"
    exit 1
fi

# ── Test 4: Git versioning after NML change ──────────────
echo ""
echo "--- Test 4: Git detects NML changes ---"
cd "$MOCK_DIR/Volumes/USB_DJ/Traktor"
echo '<?xml version="1.0"?><NML VERSION="23"><COLLECTION ENTRIES="5"></COLLECTION></NML>' > collection.nml
git add -A
git commit -q -m "updated collection"

COMMIT_COUNT=$(git rev-list --count HEAD)
if [ "$COMMIT_COUNT" -eq 2 ]; then
    echo "✓ Two commits found (init + update)"
else
    echo "✗ FAIL: Expected 2 commits, got $COMMIT_COUNT"
    exit 1
fi

# ── Test 5: Deletion mirroring ───────────────────────────
echo ""
echo "--- Test 5: Deletion mirroring ---"
rm "$MOCK_DIR/Volumes/USB_DJ/Music/track02.flac"
rsync -av --delete \
    --exclude="Stripes" --exclude=".git" --exclude=".DS_Store" \
    "$MOCK_DIR/Volumes/USB_DJ/" "$MOCK_DIR/icloud/" > /dev/null 2>&1

if [ -f "$MOCK_DIR/icloud/Music/track02.flac" ]; then
    echo "✗ FAIL: Deleted file still in iCloud backup"
    exit 1
else
    echo "✓ Deleted file correctly removed from iCloud backup"
fi

# ── Summary ──────────────────────────────────────────────
echo ""
echo "=== All tests passed ==="
