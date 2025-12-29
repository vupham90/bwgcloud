## Plan: Bitwarden Backup Script Improvements

Refactor the backup script to authenticate via macOS keychain, save backups to a manually-selected local directory, remove retention logic, and harden the Docker container to leave no trace after execution.

### Steps

1. **Add keychain retrieval for Bitwarden API key** in [backup.sh](backup.sh): Replace hardcoded environment variable approach with `security find-generic-password` to retrieve `BW_CLIENTID` and `BW_CLIENTSECRET` from macOS keychain. Add error handling if keychain lookup fails.

2. **Replace GCS upload with local directory selection** in [backup.sh](backup.sh): Remove `gcloud storage` commands and GCS bucket logic. Add interactive prompt or environment variable to accept a local backup directory path, then use `cp` to copy the backup file there instead.

3. **Remove retention cleanup logic** in [backup.sh](backup.sh): Delete the entire "Step 6: Cleanup old backups" section and related `RETENTION_DAYS` variable initialization. Keep only the local file cleanup step.

4. **Switch to Docker Hardened Images base** in [Dockerfile](Dockerfile): Replace `debian:bookworm-slim` with `docker-hardened-images/debian:bookworm-slim` for minimal CVE surface. Remove Google Cloud CLI installation entirely (no longer needed for local backup).

5. **Add tmpfs mounts for no-trace execution** in [Dockerfile](Dockerfile): Configure tmpfs volumes for `/tmp`, `/var/tmp`, `/var/log`, and bash history location. This ensures all traces are purged from memory when container exits.

6. **Update entrypoint.sh validation**: Modify [entrypoint.sh](entrypoint.sh) to remove `BW_CLIENTSECRET`, `EXPORT_PASSWORD`, `GCS_BUCKET`, and `GOOGLE_APPLICATION_CREDENTIALS` from required environment variables. Validate only necessary vars (keychain env vars if needed, backup directory).

7. **Add cleanup in entrypoint.sh** after backup completes: Clear `/root/.bash_history`, `/tmp/**`, logs, and cache files before graceful exit. Use container's `--rm` flag to auto-clean after execution.

7. **Update README.md**: Document new keychain setup instructions, local directory backup workflow, and simplified environment variable requirements. Update troubleshooting and security considerations sections.

### Implementation Notes

1. **Keychain Account Names**: Use fixed names (e.g., `bitwarden_client_id`, `bitwarden_client_secret`, `bitwarden_password`)—simplifies script.

2. **Backup Directory**: Support both environment variable and direct user input—if `BACKUP_DIR` env var not set, prompt user for path interactively.

3. **Encryption**: Remove `--password` flag from export command since backup will be stored on encrypted drive/folder.

4. **Docker No-Trace**: Add cleanup in entrypoint.sh after backup completes to remove bash history, logs, and temp files.
