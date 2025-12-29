## Plan: Backup Wrapper + Script Consolidation

Move macOS Keychain access to a host-side wrapper and consolidate the container execution to a single script. The container will only read environment variables; the wrapper will inject secrets (from env or Keychain) and mount the backup directory. This removes Keychain calls from the container and fixes the current breakage.

### Steps
1. Add macOS wrapper [run_backup.sh](run_backup.sh): retrieves `BW_CLIENTID`, `BW_CLIENTSECRET`, `BW_PASSWORD` from Keychain if envs unset; accepts `-d` to mount host dir to `/backups` and sets `BACKUP_DIR=/backups`; adds `--tmpfs` mounts; runs `bitwarden-local-backup` with `--rm`.
2. Consolidate container scripts: make [backup.sh](backup.sh) the sole entrypoint; remove Keychain calls; rely only on env vars for `BW_CLIENTID`, `BW_CLIENTSECRET`, `BW_PASSWORD`, `BACKUP_DIR`. Prompt for `BACKUP_DIR` only when `-it` is used; fail with guidance otherwise.
3. Update [Dockerfile](Dockerfile): set `ENTRYPOINT` to [backup.sh](backup.sh); keep Debian base and `bw` install; retain non-root user and `VOLUME ["/tmp", "/var/tmp"]` (wrapper will pass `--tmpfs`).
4. Update documentation in [README.md](README.md): add wrapper usage with options; show direct `docker run` alternative; clarify Keychain is host-only and container uses env vars.
5. Add simple integration tests: run wrapper with (a) env-only creds, (b) Keychain-injected creds; verify backup file created in mounted dir with expected naming and non-empty content.

### Further Considerations
1. Image tag: expose wrapper `-i IMAGE` option for custom tags (local vs registry).
2. Non-interactive mode: require `-d` when `--non-interactive` (no prompt available).
3. Security: ensure wrapper does not echo secrets; prefer `--env` vars and avoid writing secrets to disk.