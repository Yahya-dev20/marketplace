#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
env_file="$root/infrastructure/docker/.env"
test -f "$env_file" || { echo "Missing $env_file" >&2; exit 1; }
disk_free_percent=$(df -P "$root" | awk 'NR==2 {gsub(/%/, "", $5); print 100-$5}')
if [ "$disk_free_percent" -lt 10 ]; then
    echo "SonarQube needs at least 10% free disk; only ${disk_free_percent}% is free." >&2
    exit 1
fi

set -a
source "$env_file"
set +a
if [ -z "${SONAR_DB_PASSWORD:-}" ]; then
    SONAR_DB_PASSWORD=$(openssl rand -hex 16)
    printf '\nSONAR_DB_PASSWORD=%s\n' "$SONAR_DB_PASSWORD" >> "$env_file"
    chmod 600 "$env_file"
fi
export SONAR_DB_PASSWORD
docker network inspect docker_default >/dev/null
docker compose --env-file "$env_file" -f "$root/infrastructure/sonarqube/compose.yaml" up -d
echo 'SonarQube starting at http://127.0.0.1:9000/'
echo 'Generate an analysis token in My Account > Security and save it as SONAR_TOKEN in the ignored .env file.'
