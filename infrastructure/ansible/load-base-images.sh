#!/usr/bin/env bash
set -euo pipefail

node=devops-marketplace-control-plane
existing=$(docker exec "$node" ctr -n k8s.io images list -q)
for service in user-service catalog-service cart-service order-service notification-service api-gateway frontend; do
    image="marketplace/$service:1.0"
    docker image inspect "$image" >/dev/null
    if ! printf '%s\n' "$existing" | grep -Fxq "docker.io/$image"; then
        kind load docker-image --name devops-marketplace "$image"
        echo "loaded: $image"
    fi
done
