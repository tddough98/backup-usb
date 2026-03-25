# dj-backup

Automated backup system for a Traktor DJ library on a USB drive. Syncs to iCloud Drive and an optional second physical USB on mount.

## What it does

1. **Git-versions your `collection.nml`** — every backup run commits the current state so you can roll back to any point in time
2. **Syncs the full USB to iCloud Drive** via `rsync` — macOS handles the cloud upload transparently
3. **Mirrors to a second USB** if one is connected — a true physical redundancy layer
4. **Auto-triggers on mount** via a macOS LaunchAgent watching `/Volumes`

## Prerequisites

- macOS (uses LaunchAgents and iCloud Drive paths)
- Git installed (`xcode-select --install` if needed)
- iCloud Drive enabled with sufficient storage
- A primary DJ USB drive
- (Optional) A second USB for physical backup

## Quick start

```bash
# 1. Clone this repo
git clone <repo-url> ~/projects/dj-backup
cd ~/projects/dj-backup

# 2. Copy and edit the config
cp config/backup.conf.example config/backup.conf
# Edit config/backup.conf with your volume names and preferences

# 3. Initialize git in your Traktor directory (one-time)
./scripts/init-traktor-git.sh

# 4. Install the LaunchAgent
./scripts/install.sh

# 5. Done — plug in your USB and it auto-syncs
```

## Configuration

All user-specific values live in `config/backup.conf`. Nothing is hardcoded in the scripts.

| Variable | Description | Example |
|---|---|---|
| `SOURCE_VOLUME` | Mount name of your primary DJ USB | `USB_DJ` |
| `BACKUP_VOLUME` | Mount name of your backup USB | `USB_DJ_BACKUP` |
| `TRAKTOR_DIR` | Path to Traktor root relative to USB root | `Traktor` |
| `ICLOUD_SUBFOLDER` | Folder name inside iCloud Drive | `DJ-Backup` |
| `EXCLUDE_FROM_ICLOUD` | Colon-separated dirs to skip for iCloud | `Stripes:.git` |
| `EXCLUDE_FROM_USB` | Colon-separated dirs to skip for USB sync | `.DS_Store` |
| `GIT_ENABLED` | Enable NML git versioning | `true` |
| `LOG_FILE` | Where to write logs | `~/.dj-backup.log` |
| `LOG_MAX_BYTES` | Rotate log after this size | `1048576` |

## Project structure

```
dj-backup/
├── README.md
├── config/
│   ├── backup.conf.example    # Template config
│   └── backup.conf            # Your local config (gitignored)
├── scripts/
│   ├── backup.sh              # Main backup script
│   ├── init-traktor-git.sh    # One-time git init for Traktor dir
│   ├── install.sh             # Installs LaunchAgent + validates setup
│   ├── uninstall.sh           # Removes LaunchAgent
│   └── restore.sh             # Restore from iCloud or backup USB
├── launchd/
│   └── com.djbackup.plist.template   # LaunchAgent template
└── tests/
    └── test-backup.sh         # Dry-run test against mock volumes
```

## Restoring

```bash
# Restore full library from iCloud to a new USB
./scripts/restore.sh --from icloud --to /Volumes/NEW_USB

# Restore just the NML from a specific git commit
./scripts/restore.sh --nml-only --commit abc123f --to /Volumes/USB_DJ

# Restore from backup USB
./scripts/restore.sh --from usb --to /Volumes/NEW_USB
```

## Logs

Backup runs are logged to `~/.dj-backup.log` (configurable). Check it to verify syncs:

```bash
tail -f ~/.dj-backup.log
```

## Caveats

- **iCloud eviction**: macOS may offload files from your local iCloud Drive folder. Pin the backup folder via Finder → right-click → "Keep Downloaded" if you want instant local access.
- **`--delete` flag**: rsync mirrors deletions. If you remove a track from your primary USB, it gets removed from backups on next sync. The git history preserves NML state, but audio files are gone. If this worries you, set `RSYNC_DELETE=false` in config.
- **Drive letter consistency**: macOS uses volume names for mount paths, so this is generally stable. If you rename a USB, update `config/backup.conf`.
