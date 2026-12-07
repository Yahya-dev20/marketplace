#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
env_file="$root/infrastructure/docker/.env"
if [ ! -f "$env_file" ]; then
    echo "Missing $env_file; start the local PostgreSQL setup first." >&2
    exit 1
fi

set -a
source "$env_file"
set +a
if [ -z "${GRAFANA_ADMIN_PASSWORD:-}" ]; then
    GRAFANA_ADMIN_PASSWORD=$(openssl rand -hex 16)
    printf '\nGRAFANA_ADMIN_PASSWORD=%s\n' "$GRAFANA_ADMIN_PASSWORD" >> "$env_file"
    chmod 600 "$env_file"
fi

context=kind-devops-marketplace
kubectl --context "$context" apply -f "$root/infrastructure/monitoring/namespace.yaml"
printf '%s' "$GRAFANA_ADMIN_PASSWORD" |
    kubectl --context "$context" -n marketplace-monitoring create secret generic grafana-admin \
        --from-file=password=/dev/stdin --dry-run=client -o yaml |
    kubectl --context "$context" apply -f -
kubectl --context "$context" apply -f "$root/infrastructure/monitoring/monitoring.yaml"

for deployment in blackbox prometheus grafana; do
    kubectl --context "$context" -n marketplace-monitoring rollout status "deployment/$deployment" --timeout=180s
done
echo 'Monitoring ready. Use the README port-forward commands to open Grafana and Prometheus.'
