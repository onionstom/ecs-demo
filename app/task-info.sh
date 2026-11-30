#!/bin/sh
# Runs at container start (via the nginx image's /docker-entrypoint.d hook).
# Writes the task's identity so the page badge / demo script can show which task served a request.
set -eu

WEBROOT=/usr/share/nginx/html
META=""

# ECS injects ECS_CONTAINER_METADATA_URI_V4 into every task. Outside ECS (e.g. docker run locally) it's unset.
if [ -n "${ECS_CONTAINER_METADATA_URI_V4:-}" ]; then
  META=$(wget -qO- -T 2 "${ECS_CONTAINER_METADATA_URI_V4}/task" 2>/dev/null || true)
fi

TASK_ID=$(echo "$META" | sed -n 's/.*"TaskARN":"[^"]*\/\([^"]*\)".*/\1/p')
AZ=$(echo "$META" | sed -n 's/.*"AvailabilityZone":"\([^"]*\)".*/\1/p')
IP=$(hostname -i 2>/dev/null | awk '{print $1}')

TASK_ID=${TASK_ID:-local}
AZ=${AZ:-local}
IP=${IP:-unknown}
VERSION=${APP_VERSION:-dev}
STARTED=$(date -u +%Y-%m-%dT%H:%M:%SZ)

printf 'task=%s az=%s ip=%s build=%s\n' "$TASK_ID" "$AZ" "$IP" "$VERSION" > "$WEBROOT/whoami.txt"
printf '{"task":"%s","az":"%s","ip":"%s","build":"%s","started":"%s"}\n' \
  "$TASK_ID" "$AZ" "$IP" "$VERSION" "$STARTED" > "$WEBROOT/task.json"

echo "40-task-info.sh: task=$TASK_ID az=$AZ ip=$IP build=$VERSION"
