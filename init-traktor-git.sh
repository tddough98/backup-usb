#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONF="$PROJECT_DIR/config/backup.conf"

if [ ! -f "$CONF" ]; then
    echo "ERROR: Config not found. Copy backup.conf.example to backup.conf first."
    exit 1
fi

source "$CONF"

SOURCE="/Volumes/$SOURCE_VOLUME"
TRAKTOR_PATH="$SOURCE/$TRAKTOR_DIR"

if [ ! -d "$TRAKTOR_PATH" ]; then
    echo "ERROR: Traktor directory not found at $TRAKTOR_PATH"
    echo "Make sure your DJ USB ($SOURCE_VOLUME) is mounted."
    exit 1
fi

if [ -d "$TRAKTOR_PATH/.git" ]; then
    echo "Git repo already exists in $TRAKTOR_PATH"
    echo "Current status:"
    cd "$TRAKTOR_PATH" && git log --oneline -5
    exit 0
fi

echo "Initializing git repo in $TRAKTOR_PATH..."
cd "$TRAKTOR_PATH"
git init

# Build .gitignore — track NML and config, ignore everything else
cat > .gitignore << 'EOF'
# Track only Traktor metadata files.
# Ignore everything by default, then whitelist.
*
!.gitignore
!collection.nml
!*.conf
!*.cfg

# Always ignore these
Stripes/
Recordings/
Samples/
*.wav
*.mp3
*.flac
*.aiff
*.aif
*.m4a
*.ogg
EOF

git add -A
git commit -m "Initial commit — collection.nml snapshot"

echo ""
echo "Done! Git repo initialized at $TRAKTOR_PATH"
echo "Your collection.nml is now version-tracked."
echo ""
echo "Optional: add a remote to push to GitHub/GitLab:"
echo "  cd $TRAKTOR_PATH"
echo "  git remote add origin git@github.com:youruser/traktor-nml.git"
echo "  git push -u origin main"
