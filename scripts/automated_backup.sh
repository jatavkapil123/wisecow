
#!/bin/bash

# Automated Backup Solution

set -Eeuo pipefail

# Configuration
SOURCE_DIR="${SOURCE_DIR:-/var/www/html}"
REMOTE_USER="${REMOTE_USER:-backupuser}"
REMOTE_HOST="${REMOTE_HOST:-192.168.1.100}"
REMOTE_DIR="${REMOTE_DIR:-/home/backupuser/backups}"
RETENTION_DAYS="${RETENTION_DAYS:-7}"

LOG_DIR="./logs"
LOG_FILE="$LOG_DIR/backup.log"
TIMESTAMP=$(date +"%Y-%m-%d_%H-%M-%S")
BACKUP_NAME="backup-$TIMESTAMP"

mkdir -p "$LOG_DIR"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

fail() {
    log "ERROR: $1"
    exit 1
}

# Check dependencies
for cmd in rsync ssh; do
    command -v "$cmd" >/dev/null 2>&1 || fail "$cmd is not installed"
done

# Check source directory
[[ -d "$SOURCE_DIR" ]] || fail "Source directory does not exist: $SOURCE_DIR"

# Check SSH connectivity
log "Checking remote server connectivity..."

ssh -o BatchMode=yes \
    -o ConnectTimeout=10 \
    "$REMOTE_USER@$REMOTE_HOST" "echo connected" \
    >/dev/null 2>&1 || fail "SSH connection failed"

# Create remote backup directory
ssh "$REMOTE_USER@$REMOTE_HOST" \
    "mkdir -p '$REMOTE_DIR/$BACKUP_NAME'" \
    || fail "Could not create remote backup directory"

# Transfer backup
log "Starting backup of $SOURCE_DIR"

rsync -avz --delete \
    "$SOURCE_DIR/" \
    "$REMOTE_USER@$REMOTE_HOST:$REMOTE_DIR/$BACKUP_NAME/" \
    || fail "Backup transfer failed"

# Verify backup directory
ssh "$REMOTE_USER@$REMOTE_HOST" \
    "test -d '$REMOTE_DIR/$BACKUP_NAME'" \
    || fail "Backup verification failed"

# Remove old backups
ssh "$REMOTE_USER@$REMOTE_HOST" \
    "find '$REMOTE_DIR' -mindepth 1 -maxdepth 1 \
    -type d -name 'backup-*' -mtime +$RETENTION_DAYS \
    -exec rm -rf -- {} +" \
    || fail "Backup retention cleanup failed"

log "SUCCESS: Backup completed successfully"
log "Backup location: $REMOTE_HOST:$REMOTE_DIR/$BACKUP_NAME"

exit 0
