#!/usr/bin/env bash
set -euo pipefail

services='user-service catalog-service cart-service order-service notification-service api-gateway frontend'
tag="ci-${BUILD_NUMBER:?BUILD_NUMBER requis}"
namespace=marketplace
kind_node=${KIND_NODE:-devops-marketplace-control-plane}
registry=${LOCAL_REGISTRY:-localhost:5001}
registry_http_host=${REGISTRY_HTTP_HOST:-kind-registry:5000}
export KUBECONFIG=${KUBECONFIG:-/var/jenkins_home/kubeconfig-kind}

case "${1:-}" in
    build)
        docker version
        kubectl get node "$kind_node"
        context=$(mktemp -d)
        trap 'rm -rf "$context"' EXIT
        base_tag=${CD_BASE_TAG:-1.0}
        for service in $services; do
            base_image="marketplace/$service:$base_tag"
            docker image inspect "$base_image" >/dev/null
            if [ "$service" = frontend ]; then
                test -f frontend/dist/index.html
                cp -R frontend/dist "$context/dist"
                cp frontend/nginx.conf "$context/nginx.conf"
                dockerfile=frontend-runtime.Dockerfile
            else
                set -- "backend/$service/target/"*.jar
                test "$#" -eq 1
                test -f "$1"
                cp "$1" "$context/app.jar"
                dockerfile=java-runtime.Dockerfile
            fi
            docker build --pull=false --provenance=false --network=host \
                --build-arg "BASE_IMAGE=$base_image" \
                -f "infrastructure/jenkins/$dockerfile" \
                -t "marketplace/$service:$tag" "$context"
        done
        ;;
    push)
        for service in $services; do
            image="$registry/marketplace/$service:$tag"
            docker tag "marketplace/$service:$tag" "$image"
            docker push "$image"
        done
        ;;
    verify-registry)
        test "$(curl --fail --silent "http://$registry_http_host/v2/" | tr -d '\n')" = '{}'
        for service in $services; do
            curl --fail --silent --show-error --head \
                --header 'Accept: application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' \
                "http://$registry_http_host/v2/marketplace/$service/manifests/$tag" >/dev/null
        done
        check="registry-pull-check-${BUILD_NUMBER}"
        kubectl -n "$namespace" run "$check" \
            --image="$registry/marketplace/frontend:$tag" \
            --image-pull-policy=Always --restart=Never \
            --command -- sh -c 'true'
        trap 'kubectl -n "$namespace" delete pod "$check" --ignore-not-found --wait=false >/dev/null' EXIT
        kubectl -n "$namespace" wait "pod/$check" --for=jsonpath='{.status.phase}'=Succeeded --timeout=120s
        ;;
    deploy)
        for service in $services; do
            kubectl -n "$namespace" set image "deployment/$service" "$service=$registry/marketplace/$service:$tag"
        done
        for service in $services; do
            kubectl -n "$namespace" rollout status "deployment/$service" --timeout=180s
        done
        attempt=1
        until kubectl -n "$namespace" exec deploy/frontend -- wget -qO /dev/null http://127.0.0.1/api/catalog/products; do
            if [ "$attempt" -ge 30 ]; then exit 1; fi
            attempt=$((attempt + 1))
            sleep 4
        done
        kubectl -n "$namespace" get deployments
        ;;
    *) echo 'Usage: deploy.sh build|push|verify-registry|deploy' >&2; exit 2 ;;
esac
