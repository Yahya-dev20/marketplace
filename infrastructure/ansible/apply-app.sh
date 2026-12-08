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
manifests="$root/infrastructure/kubernetes"
kubectl --context "$context" apply -f "$manifests/configmap.yaml"

if kubectl --context "$context" -n marketplace get deployment/postgres >/dev/null 2>&1; then
    # Preserve the running database Pod and its bound PVC.
    echo 'postgres deployment already exists; preserving its image and storage'
else
    kubectl --context "$context" apply -f "$manifests/postgres.yaml"
fi

for service in user-service catalog-service cart-service order-service notification-service api-gateway frontend; do
    file="$manifests/$service.yaml"
    if kubectl --context "$context" -n marketplace get "deployment/$service" >/dev/null 2>&1; then
        # Existing images are owned by Jenkins. Each file's second YAML document
        # is its Service, so an Ansible rerun cannot replace a deployed image.
        awk '/^---[[:space:]]*$/ { document++; next } document == 1 { print }' "$file" |
            kubectl --context "$context" apply -f -
    else
        kubectl --context "$context" apply -f "$file"
    fi
done

kubectl --context "$context" -n marketplace scale deployment/frontend --replicas=2
kubectl --context "$context" -n marketplace scale deployment/api-gateway --replicas=2
kubectl --context "$context" apply -f "$manifests/catalog-hpa.yaml"
kubectl --context "$context" -n marketplace rollout status deployment/postgres --timeout=180s
