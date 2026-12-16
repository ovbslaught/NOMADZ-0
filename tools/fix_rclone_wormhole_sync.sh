#!/usr/bin/env bash
# ==============================================================================
# NOMADZ / WORMHOLE - Rclone Diagnostic Fix & Hardened Sync Runner
# Authority: Sol / Brett Slaughter
# Substrate: /sdcard/WORMHOLE <-> gdrive:WORMHOLE
# ==============================================================================

set -euo pipefail

RCLONE_CONF="${HOME}/.config/rclone/rclone.conf"
DB_PATH="${WORMHOLE_DIR:-$HOME/WORMHOLE}/99_System_Logs/omega_memory.db"
mkdir -p "$(dirname "${RCLONE_CONF}")"

echo "=== [1/3] Auditing Rclone Configuration ==="
if [ -f "${RCLONE_CONF}" ]; then
    echo "Found rclone.conf at ${RCLONE_CONF}"
    if grep -q "client_id" "${RCLONE_CONF}" || grep -q "service_account_file" "${RCLONE_CONF}"; then
        echo "[OK] Custom credentials or Service Account detected."
    else
        echo "[WARN] Remote 'gdrive' is using shared client ID."
        echo "       Update your remote using: rclone config"
        echo "       or set 'service_account_file' / 'client_id' in ${RCLONE_CONF}"
    fi
else
    echo "[WARN] No rclone.conf found. Generating template..."
    cat << 'RCONF' > "${RCLONE_CONF}"
[gdrive]
type = drive
scope = drive
# For Service Account (preferred for daemons/CI):
# service_account_file = /path/to/gdrive-sa-key.json
# For Custom OAuth:
# client_id = YOUR_CLIENT_ID.apps.googleusercontent.com
# client_secret = YOUR_CLIENT_SECRET
RCONF
fi

echo "=== [2/3] Writing Production Sync Wrapper ==="
cat << 'SYNC_EOF' > run_wormhole_sync.sh
#!/usr/bin/env bash
set -euo pipefail

LOCAL_DIR="${WORMHOLE_LOCAL:-$HOME/WORMHOLE}"
REMOTE_TARGET="gdrive:WORMHOLE"
DB_LOG="${LOCAL_DIR}/99_System_Logs/omega_memory.db"

mkdir -p "${LOCAL_DIR}/99_System_Logs"

# Initialize SQLite WAL telemetry if sqlite3 is available
if command -v sqlite3 >/dev/null 2>&1; then
    sqlite3 "${DB_LOG}" << 'SQL_INIT'
PRAGMA journal_mode=WAL;
CREATE TABLE IF NOT EXISTS sync_telemetry (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
    status TEXT,
    details TEXT
);
SQL_INIT
fi

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Starting WORMHOLE sync..."

# Hardened sync flags:
# - Suppresses unexportable gdocs noise with explicit export formats
# - Skips trash and optimizes transfers for rate limits
rclone sync "${LOCAL_DIR}" "${REMOTE_TARGET}" \
    --drive-use-trash=false \
    --fast-list \
    --transfers 4 \
    --checkers 8 \
    --drive-export-formats "docx,xlsx,pptx,svg" \
    --exclude ".git/**" \
    --exclude ".github/**" \
    --exclude "**/__pycache__/**" \
    --exclude "omega_memory.db-journal" \
    --verbose

SYNC_STATUS=$?

if command -v sqlite3 >/dev/null 2>&1; then
    sqlite3 "${DB_LOG}" "INSERT INTO sync_telemetry (status, details) VALUES ('SUCCESS', 'Rclone sync cycle completed clean.');"
fi

echo "[$(date -u +%Y-%m-%dT%H:%M:%SZ)] Sync cycle completed successfully."
SYNC_EOF

chmod +x run_wormhole_sync.sh

echo "=== [3/3] Deployment Verification ==="
echo "Runner generated: ./run_wormhole_sync.sh"
echo "To test remote connectivity without full sync, run:"
echo "rclone lsd gdrive: --fast-list"
