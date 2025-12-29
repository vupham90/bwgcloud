#!/bin/bash
set -euo pipefail

# Logging function
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S UTC')] $1"
}

log "Starting Bitwarden backup process..."

# Step 1: Validate credentials from environment (wrapper injects these)
if [ -z "${BW_CLIENTID:-}" ] || [ -z "${BW_CLIENTSECRET:-}" ] || [ -z "${BW_PASSWORD:-}" ]; then
    log "ERROR: Missing credentials. Provide BW_CLIENTID, BW_CLIENTSECRET, BW_PASSWORD via environment."
    log "Hint: Use run_backup.sh on macOS to inject from Keychain."
    exit 1
fi

# Step 2: Set backup directory (always /backups in container)
TARGET_BACKUP_DIR="/backups"

# Validate backup directory exists (should be mounted by wrapper)
if [ ! -d "${TARGET_BACKUP_DIR}" ]; then
    log "ERROR: Backup directory ${TARGET_BACKUP_DIR} does not exist."
    log "Ensure the wrapper mounts a host directory to /backups."
    exit 1
fi

TIMESTAMP=$(date -u +'%Y-%m-%d-%H%M%S')
BACKUP_FILENAME="bitwarden-backup-${TIMESTAMP}.json"
BACKUP_PATH="${TARGET_BACKUP_DIR}/${BACKUP_FILENAME}"

log "Backup will be saved to: ${BACKUP_PATH}"

# Step 3: Login to Bitwarden with API key
log "Authenticating to Bitwarden..."
if ! bw login --apikey 2>&1; then
    log "ERROR: Failed to login to Bitwarden"
    exit 1
fi

# Step 4: Unlock vault
log "Unlocking Bitwarden vault..."
if ! BW_SESSION=$(bw unlock --passwordenv BW_PASSWORD --raw 2>&1); then
    log "ERROR: Failed to unlock Bitwarden vault"
    exit 1
fi

export BW_SESSION

# Step 5: Export vault (unencrypted - will be stored on encrypted drive)
log "Exporting Bitwarden vault to ${BACKUP_FILENAME}..."
log "Using unencrypted JSON export (will be stored on encrypted drive)"
if ! bw export --format json --output "${BACKUP_PATH}" 2>&1; then
    log "ERROR: Failed to export Bitwarden vault"
    exit 2
fi

# Verify export file exists and is not empty
if [ ! -s "${BACKUP_PATH}" ]; then
    log "ERROR: Export file is empty or does not exist"
    exit 2
fi

FILE_SIZE=$(stat -f%z "${BACKUP_PATH}" 2>/dev/null || stat -c%s "${BACKUP_PATH}" 2>/dev/null)
log "Export completed successfully (${FILE_SIZE} bytes)"

# Step 6: Lock vault and logout
log "Locking Bitwarden vault..."
bw lock || true
bw logout || true

# Step 7: Cleanup traces for security
log "Cleaning up traces..."
rm -f ~/.bash_history 2>/dev/null || true
rm -rf /tmp/* 2>/dev/null || true
rm -rf /var/tmp/* 2>/dev/null || true
rm -rf ~/.cache/* 2>/dev/null || true

log "Backup process completed successfully!"
exit 0
