#!/bin/sh
set -eu

services='user-service catalog-service cart-service order-service notification-service api-gateway frontend'
tag="ci-${BUILD_NUMBER:?BUILD_NUMBER requis}"
namespace=marketplace
kind_node=${KIND_NODE:-devops-marketplace-control-plane}
export KUBECONFIG=${KUBECONFIG:-/var/jenkins_home/kubeconfig-kind}

case "${1:-}" in
    build)
        docker version
        kubectl get node "$kind_node"
        for service in $services; do
            context="backend/$service"
            if [ "$service" = frontend ]; then context=frontend; fi
            docker build -t "marketplace/$service:$tag" "$context"
        done
        ;;
    load)
        archive=$(mktemp)
        remote_archive="/tmp/marketplace-$tag.tar"
        cleanup() {
            rm -f "$archive"
            docker exec "$kind_node" rm -f "$remote_archive" >/dev/null 2>&1 || true
        }
        trap cleanup EXIT
        set --
        for service in $services; do set -- "$@" "marketplace/$service:$tag"; done
        docker save -o "$archive" "$@"
        docker cp "$archive" "$kind_node:$remote_archive"
        docker exec "$kind_node" ctr --namespace k8s.io images import "$remote_archive"
        ;;
    deploy)
        for service in $services; do
            kubectl -n "$namespace" set image "deployment/$service" "$service=marketplace/$service:$tag"
        done
        for service in $services; do
            kubectl -n "$namespace" rollout status "deployment/$service" --timeout=180s
        done
        kubectl -n "$namespace" exec deploy/frontend -- wget -qO /dev/null http://127.0.0.1/api/catalog/products
        kubectl -n "$namespace" get deployments
        ;;
    *) echo 'Usage: deploy.sh build|load|deploy' >&2; exit 2 ;;
esac
