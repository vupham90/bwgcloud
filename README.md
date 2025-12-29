# Bitwarden Local Backup

Quick Start (macOS wrapper):

```bash
./run_backup.sh -d /Volumes/Encrypted/backups
```

This wrapper injects Bitwarden credentials from macOS Keychain (or env), mounts your encrypted backup directory, and runs the container with tmpfs + `--rm` for no-trace execution.

Docker container for backing up your Bitwarden vault to a local encrypted directory.

## Features

- 🔐 Secure Bitwarden vault export using official CLI
- 💾 Backup to local encrypted directory or drive
- 🔒 Non-root container execution for security
- ⚡ One-shot execution designed for external schedulers
- 🗑️ Hardened Docker image with no-trace execution (tmpfs, history cleanup)
- 🎯 Keychain integration for secure credential management

## Prerequisites

### 1. macOS Keychain Setup

Store your Bitwarden credentials in macOS keychain:

```bash
# Add client ID
security add-generic-password -a "bitwarden_client_id" -s "bitwarden" -w "user.xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"

# Add client secret
security add-generic-password -a "bitwarden_client_secret" -s "bitwarden" -w "your-client-secret"

# Add master password
security add-generic-password -a "bitwarden_password" -s "bitwarden" -w "your-master-password"
```

To retrieve your Bitwarden API credentials:

1. Log in to your Bitwarden web vault: https://vault.bitwarden.com
2. Go to **Settings** → **Security** → **Keys**
3. Click **View API Key**
4. Copy your `client_id` and `client_secret`

### 2. Encrypted Backup Directory

Prepare an encrypted directory or drive for backups. Examples:

- **macOS FileVault**: Enable full-disk encryption
- **External encrypted drive**: Use Disk Utility to create an encrypted volume
- **Encrypted folder**: Use third-party tools like Cryptomator or VeraCrypt

## Usage

### Build the Docker Image

```bash
docker build -t bitwarden-local-backup .
```

### Run Backup via Wrapper (Recommended)

```bash
./run_backup.sh -d /Volumes/Encrypted/backups
```

Options:
- `-d DIR` mount a host backup directory to `/backups` inside the container
- `-i IMAGE` override image tag (default: `bitwarden-local-backup`)
- `--no-tmpfs` disable tmpfs mounts
- `--non-interactive` run without `-it` (requires `-d`)

### Run Backup Directly (Alternative)

```bash
docker run --rm -it \
  --tmpfs /tmp \
  --tmpfs /var/tmp \
  -e BW_CLIENTID="$(security find-generic-password -a bitwarden_client_id -w)" \
  -e BW_CLIENTSECRET="$(security find-generic-password -a bitwarden_client_secret -w)" \
  -e BW_PASSWORD="$(security find-generic-password -a bitwarden_password -w)" \
  -e BACKUP_DIR="/backups" \
  -v /Volumes/Encrypted/backups:/backups \
  bitwarden-local-backup
```

### Run with Custom Mount Points

Mount an encrypted volume and specify its path:

```bash
docker run --rm \
  -e BACKUP_DIR="/backups" \
  -v /Volumes/MyEncryptedDrive:/backups \
  bitwarden-local-backup
```

### Using with Cron or Scheduler

For automated backups, use environment variable to avoid interactive prompts:

```bash
# Add to crontab
0 2 * * * docker run --rm -e BACKUP_DIR="/Volumes/Encrypted/backups" bitwarden-local-backup >> /var/log/bitwarden-backup.log 2>&1
```

## Environment Variables

### Optional

| Variable | Description | Example |
|----------|-------------|---------||
| `BACKUP_DIR` | Directory where backups will be saved | `/Volumes/Encrypted/backups` |

**Note:** If `BACKUP_DIR` is not set, the script will prompt you interactively.

## Backup Files

Backups are stored with timestamp filenames:
- Format: `bitwarden-backup-YYYY-MM-DD-HHMMSS.json`
- Example: `bitwarden-backup-2025-12-29-143022.json`
- Location: In the directory you specify (encrypted drive/folder)
- Format: Standard JSON (unencrypted, stored on encrypted drive for protection)

### What You Need

To restore your Bitwarden vault, you'll need:

1. **Backup file from GCS** - The exported encrypted JSON file
2. **Encryption password** - The `EXPORT_PASSWORD` value used during backup
3. **Bitwarden account access** - Your Bitwarden account to import into

### Download Backup from GCS

**List available backups:**

```bash
gcloud storage ls gs://bitwarden_backup/
```

**Download a specific backup:**

```bash
gcloud storage cp gs://bitwarden_backup/bitwarden-backup-2025-11-23-143022.json ~/bitwarden-restore.json
```

### Import to Bitwarden

**Option 1: Via Web Vault**

1. Log in to https://vault.bitwarden.com
2. Go to **Tools** → **Import Data**
3. Select format: **Bitwarden (encrypted_json)**
4. Upload your backup file
5. Enter your `EXPORT_PASSWORD`
6. Click **Import Data**

**Option 2: Via Bitwarden CLI**

```bash
# Install Bitwarden CLI if not already installed
# https://bitwarden.com/help/cli/

# Login to Bitwarden
bw login

# Unlock vault
bw unlock

# Import JSON backup
bw import bitwardenjson ~/path/to/bitwarden-backup-2025-12-29-143022.json
```

⚠️ **Important:** Importing will add items to your vault, not replace them. If you want a clean restore, consider deleting existing items first.

## Security Features

### Container Security

- ✅ Uses Docker Hardened Images (minimal, near-zero CVEs)
- ✅ Non-root user execution (`uid 1000`)
- ✅ Temporary files stored in tmpfs (cleared automatically on exit)
- ✅ Bash history and cache files removed after backup completes
- ✅ All traces purged when container exits (use `--rm` flag)

### Credential Security

- ✅ Bitwarden credentials retrieved from macOS keychain (not stored in environment)
- ✅ No credentials passed through docker run command
- ✅ Credentials only loaded when script executes

### Backup Security

- ✅ Backups stored only on encrypted drives/folders
- ✅ No retention policy = backups never auto-deleted (you manage them)
- ✅ JSON export format (unencrypted but on encrypted storage)

## Exit Codes

| Code | Description |
|------|-------------|
| `0` | Success |
| `1` | Bitwarden authentication or keychain access failed |
| `2` | Bitwarden export failed |

## Troubleshooting

### "Failed to retrieve bitwarden_client_id from keychain"

- Verify credentials are stored in keychain:
  ```bash
  security find-generic-password -a "bitwarden_client_id" -s "bitwarden"
  ```
- Re-add credential if missing:
  ```bash
  security add-generic-password -a "bitwarden_client_id" -s "bitwarden" -w "your-client-id"
  ```

### "Failed to unlock Bitwarden vault"

- Verify master password is correct in keychain
- Test keychain access:
  ```bash
  security find-generic-password -a "bitwarden_password" -s "bitwarden" -w
  ```

### Interactive Prompt Doesn't Appear

- Set `BACKUP_DIR` environment variable instead of relying on interactive prompt
- Ensure container is not run with `-i` (interactive) flag if using scheduled execution

### "Permission denied" on backup directory

- Verify the mount path has write permissions
- Check if the encrypted volume is mounted before running container
- Ensure container user (uid 1000) can write to the mounted directory

## License

MIT