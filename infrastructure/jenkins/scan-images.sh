#!/usr/bin/env bash
set -euo pipefail

tag="ci-${BUILD_NUMBER:?BUILD_NUMBER is required}"
services=(user-service catalog-service cart-service order-service notification-service api-gateway frontend)
report_dir=${TRIVY_REPORT_DIR:-reports/trivy}
mkdir -p "$report_dir"

# The Docker socket belongs to the host daemon, so reports are written by this
# shell from Trivy stdout. The named volume keeps the vulnerability database.
for service in "${services[@]}"; do
    image="marketplace/$service:$tag"
    report="$report_dir/$service.json"
    docker image inspect "$image" >/dev/null
    echo "Scanning $image"
    docker run --rm \
        -v /var/run/docker.sock:/var/run/docker.sock \
        -v marketplace_trivy_cache:/root/.cache/ \
        aquasec/trivy:0.77.0 image \
        --image-src docker --scanners vuln --ignore-unfixed \
        --timeout 15m --format json "$image" > "$report"
    docker run --rm \
        -v /var/run/docker.sock:/var/run/docker.sock \
        -v marketplace_trivy_cache:/root/.cache/ \
        aquasec/trivy:0.77.0 image \
        --image-src docker --scanners vuln --ignore-unfixed \
        --timeout 15m --severity HIGH,CRITICAL --exit-code 1 "$image"
done
