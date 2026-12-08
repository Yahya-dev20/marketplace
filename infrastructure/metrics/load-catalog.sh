#!/usr/bin/env bash
set -euo pipefail

duration=${1:-150}
workers=${2:-8}
[[ "$duration" =~ ^[0-9]+$ ]] && (( duration >= 10 && duration <= 240 )) || {
    echo 'Duration must be 10–240 seconds.' >&2; exit 2;
}
[[ "$workers" =~ ^[0-9]+$ ]] && (( workers >= 1 && workers <= 16 )) || {
    echo 'Workers must be 1–16.' >&2; exit 2;
}

context=kind-devops-marketplace
port=18082
kubectl --context "$context" -n marketplace port-forward \
    --address 127.0.0.1 service/catalog-service "$port:8082" >/tmp/devops-m-catalog-port-forward.log 2>&1 &
forward_pid=$!
trap 'kill "$forward_pid" 2>/dev/null || true; wait "$forward_pid" 2>/dev/null || true' EXIT

ready=false
for _ in $(seq 1 30); do
    if curl --fail --silent --max-time 2 "http://127.0.0.1:$port/api/catalog/products" >/dev/null; then
        ready=true
        break
    fi
    sleep 1
done
"$ready" || { cat /tmp/devops-m-catalog-port-forward.log >&2; exit 1; }

deadline=$((SECONDS + duration))
echo "Sending local catalog traffic for ${duration}s with ${workers} workers."
worker_pids=()
for _ in $(seq 1 "$workers"); do
    (
        while (( SECONDS < deadline )); do
            curl --silent --output /dev/null --max-time 4 \
                "http://127.0.0.1:$port/api/catalog/products" || true
        done
    ) &
    worker_pids+=("$!")
done
for pid in "${worker_pids[@]}"; do wait "$pid"; done
