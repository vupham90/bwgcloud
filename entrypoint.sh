#!/bin/bash
set -euo pipefail

# Logging function
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S UTC')] $1"
}

log "Bitwarden Backup - Starting entrypoint..."

# Export backup directory if set
if [ -n "${BACKUP_DIR:-}" ]; then
    export BACKUP_DIR
fi

# Execute backup script
log "Executing backup script..."
if ! /app/backup.sh; then
    EXIT_CODE=$?
    case ${EXIT_CODE} in
        1)
            log "FATAL: Bitwarden authentication or keychain access failed"
            ;;
        2)
            log "FATAL: Bitwarden export failed"
            ;;
        *)
            log "FATAL: Unknown error occurred (exit code: ${EXIT_CODE})"
            ;;
    esac
    exit ${EXIT_CODE}
fi

# Cleanup: Remove bash history and temporary files
log "Cleaning up traces..."
rm -f ~/.bash_history 2>/dev/null || true
rm -rf /tmp/* 2>/dev/null || true
rm -rf /var/tmp/* 2>/dev/null || true
rm -rf ~/.cache/* 2>/dev/null || true

log "Backup completed successfully! Container cleanup finished."
exit 0

