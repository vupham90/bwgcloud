#!/bin/bash
set -euo pipefail

# macOS wrapper for running Bitwarden backup container
# - Retrieves creds from macOS Keychain if not provided via env
# - Mounts encrypted directory if provided
# - Adds tmpfs for no-trace execution

IMAGE_TAG="bitwarden-local-backup"
HOST_BACKUP_DIR=""
USE_TMPFS=1
INTERACTIVE=1

usage() {
  echo "Usage: $(basename "$0") -d /path/to/backup [--no-tmpfs] [--non-interactive]"
  echo "\nOptions:"
  echo "  -d DIR            Host directory to save backups (mounted to /backups) [REQUIRED]"
  echo "  --no-tmpfs        Disable tmpfs mounts (/tmp, /var/tmp)"
  echo "  --non-interactive Run without -it (requires -d)"
}

# Parse args
while [[ $# -gt 0 ]]; do
  case "$1" in
    -d)
      HOST_BACKUP_DIR="$2"; shift 2 ;;
    --no-tmpfs)
      USE_TMPFS=0; shift ;;
    --non-interactive)
      INTERACTIVE=0; shift ;;
    -h|--help)
      usage; exit 0 ;;
    *)
      echo "Unknown argument: $1"; usage; exit 1 ;;
  esac
done

# Validate required args
if [[ -z "${HOST_BACKUP_DIR}" ]]; then
  echo "ERROR: -d /path/to/backup is required" >&2
  usage
  exit 1
fi

# Validate backup directory exists
if [[ ! -d "${HOST_BACKUP_DIR}" ]]; then
  echo "ERROR: Backup directory does not exist: ${HOST_BACKUP_DIR}" >&2
  echo "Create the encrypted directory first, then run this script." >&2
  exit 1
fi

# Retrieve credentials from macOS Keychain (required)
if ! command -v security >/dev/null 2>&1; then
  echo "ERROR: macOS 'security' tool not found. This script must run on macOS." >&2
  exit 1
fi

echo "Retrieving Bitwarden credentials from macOS Keychain..."
if ! BW_CLIENTID=$(security find-generic-password -a bitwarden_client_id -w 2>&1); then
  echo "ERROR: Failed to retrieve bitwarden_client_id from Keychain" >&2
  echo "Store with: security add-generic-password -a 'bitwarden_client_id' -s 'bitwarden' -w 'your-id'" >&2
  exit 1
fi

if ! BW_CLIENTSECRET=$(security find-generic-password -a bitwarden_client_secret -w 2>&1); then
  echo "ERROR: Failed to retrieve bitwarden_client_secret from Keychain" >&2
  echo "Store with: security add-generic-password -a 'bitwarden_client_secret' -s 'bitwarden' -w 'your-secret'" >&2
  exit 1
fi

if ! BW_PASSWORD=$(security find-generic-password -a bitwarden_password -w 2>&1); then
  echo "ERROR: Failed to retrieve bitwarden_password from Keychain" >&2
  echo "Store with: security add-generic-password -a 'bitwarden_password' -s 'bitwarden' -w 'your-password'" >&2
  exit 1
fi

# Build docker run command
DOCKER_ARGS=("--rm")
if [[ ${INTERACTIVE} -eq 1 ]]; then
  DOCKER_ARGS+=("-it")
fi

# Env vars (creds)
DOCKER_ARGS+=("-e" "BW_CLIENTID=${BW_CLIENTID}")
DOCKER_ARGS+=("-e" "BW_CLIENTSECRET=${BW_CLIENTSECRET}")
DOCKER_ARGS+=("-e" "BW_PASSWORD=${BW_PASSWORD}")

# tmpfs mounts for no-trace
if [[ ${USE_TMPFS} -eq 1 ]]; then
  DOCKER_ARGS+=("--tmpfs" "/tmp")
  DOCKER_ARGS+=("--tmpfs" "/var/tmp")
fi

# Volume for backup dir (already validated to exist)
DOCKER_ARGS+=("-v" "${HOST_BACKUP_DIR}:/backups")

echo "Running: docker run ${DOCKER_ARGS[*]} ${IMAGE_TAG}"
exec docker run "${DOCKER_ARGS[@]}" "${IMAGE_TAG}"
