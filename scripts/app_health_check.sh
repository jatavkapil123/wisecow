
#!/bin/bash

# Application Health Checker

set -u

# Configuration
APP_URL="${APP_URL:-https://wisecow.diis.tech/}"
TIMEOUT="${TIMEOUT:-10}"
LOG_DIR="./logs"
LOG_FILE="$LOG_DIR/app_health.log"

mkdir -p "$LOG_DIR"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# Check curl dependency
if ! command -v curl >/dev/null 2>&1; then
    log "ERROR: curl is not installed"
    exit 1
fi

log "Checking application: $APP_URL"

# Get HTTP status code
HTTP_CODE=$(curl -L -s -o /dev/null \
    --connect-timeout "$TIMEOUT" \
    --max-time "$TIMEOUT" \
    -w "%{http_code}" \
    "$APP_URL") || HTTP_CODE="000"

# Evaluate application status
if [[ "$HTTP_CODE" =~ ^2[0-9][0-9]$ ]]; then
    log "UP: Application is healthy. HTTP Status: $HTTP_CODE"
    exit 0
else
    log "DOWN: Application is unavailable or unhealthy. HTTP Status: $HTTP_CODE"
    exit 1
fi
