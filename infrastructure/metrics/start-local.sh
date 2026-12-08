#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
context=kind-devops-marketplace
upstream=registry.k8s.io/metrics-server/metrics-server:v0.9.1
local=localhost:5001/system/metrics-server:v0.9.1
docker image inspect "$upstream" >/dev/null 2>&1 || docker pull "$upstream"
docker tag "$upstream" "$local"
docker push "$local"
kubectl --context "$context" apply -f "$root/infrastructure/metrics/components-v0.9.1.yaml"
kubectl --context "$context" -n kube-system rollout status deployment/metrics-server --timeout=180s
kubectl --context "$context" wait --for=condition=Available apiservice/v1beta1.metrics.k8s.io --timeout=120s
kubectl --context "$context" top nodes
