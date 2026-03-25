# dj-backup

Automated backup system for a Traktor DJ library stored on a USB drive. Targets macOS.

## Architecture

Pure bash — no external dependencies beyond `rsync`, `git`, and macOS builtins (`osascript`, `launchctl`).

- `scripts/backup.sh` — Main entry point. Runs git commit on NML, rsync to iCloud Drive, rsync to backup USB. Idempotent and safe to re-run.
- `scripts/init-traktor-git.sh` — One-time setup: initializes a git repo inside the Traktor directory on the USB, with a whitelist-based `.gitignore` that only tracks `collection.nml` and config files.
- `scripts/install.sh` — Generates a LaunchAgent plist from config values and loads it via `launchctl bootstrap`. The agent watches `/Volumes/<SOURCE_VOLUME>` and triggers `backup.sh` on mount.
- `scripts/uninstall.sh` — Removes the LaunchAgent.
- `scripts/restore.sh` — Restores from iCloud or backup USB, with support for `--nml-only`, `--commit <hash>` (git restore), and `--dry-run`.
- `config/backup.conf` — All user-specific values (volume names, exclude lists, flags). Gitignored. `backup.conf.example` is the template.

## Key design decisions

- iCloud sync uses `rsync` to `~/Library/Mobile Documents/com~apple~CloudDocs/` — macOS handles the actual cloud upload. No rclone or API calls needed.
- `Stripes/` (waveform cache) excluded from iCloud to save space, but included in USB-to-USB sync.
- `--delete` flag mirrors deletions by default. Configurable via `RSYNC_DELETE` in conf.
- `ThrottleInterval=30` in the LaunchAgent prevents rapid-fire triggers.
- Git tracks NML via whitelist `.gitignore` (ignore everything, then `!collection.nml`).

## Testing

```bash
bash tests/test-backup.sh
```

Uses mock volumes in `/tmp` — does not touch real drives or iCloud. Tests git init, rsync include/exclude behavior, deletion mirroring, and commit counting.

## Conventions

- All scripts resolve config relative to their own location via `SCRIPT_DIR` / `PROJECT_DIR`.
- ShellCheck clean (`# shellcheck disable=SC2086` where word splitting is intentional for rsync flags).
- Logs go to `~/.dj-backup.log` with simple size-based rotation.

## Potential improvements

- [ ] Push git commits to a remote (GitHub/GitLab) after local commit
- [ ] Configurable rsync bandwidth limiting for large initial syncs
- [ ] Checksums / integrity verification post-sync
- [ ] Slack or Pushover notification support
- [ ] Brew formula or Makefile for installation
