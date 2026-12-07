#!/usr/bin/env bash
set -euo pipefail

services='user-service catalog-service cart-service order-service notification-service api-gateway'
tag=${1:-1.0}
context=$(mktemp -d)
trap 'rm -rf "$context"' EXIT

for service in $services; do
    set -- "backend/$service/target/"*.jar
    test "$#" -eq 1
    test -f "$1"
    cp "$1" "$context/app.jar"
    docker build --pull=false \
        -f infrastructure/jenkins/bootstrap-java.Dockerfile \
        -t "marketplace/$service:$tag" "$context"
    rm "$context/app.jar"
done

test -f frontend/dist/index.html
cp -R frontend/dist "$context/dist"
cp frontend/nginx.conf "$context/nginx.conf"
docker build --pull=false \
    -f infrastructure/jenkins/bootstrap-frontend.Dockerfile \
    -t "marketplace/frontend:$tag" "$context"
