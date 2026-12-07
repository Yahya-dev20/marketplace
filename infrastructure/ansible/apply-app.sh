#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
env_file="$root/infrastructure/docker/.env"
test -f "$env_file" || { echo "Missing $env_file" >&2; exit 1; }
set -a
source "$env_file"
set +a
: "${POSTGRES_PASSWORD:?POSTGRES_PASSWORD is required}"

context=kind-devops-marketplace
printf '%s' "$POSTGRES_PASSWORD" |
    kubectl --context "$context" -n marketplace create secret generic marketplace-db \
        --from-file=postgres-password=/dev/stdin --dry-run=client -o yaml |
    kubectl --context "$context" apply -f -
kubectl --context "$context" apply -f "$root/infrastructure/kubernetes"
kubectl --context "$context" -n marketplace rollout status deployment/postgres --timeout=180s
