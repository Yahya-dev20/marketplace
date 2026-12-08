#!/usr/bin/env bash
set -euo pipefail

registry_name=kind-registry
registry_port=5001
cluster_name=devops-marketplace

kind get clusters | grep -Fxq "$cluster_name"
docker network inspect kind >/dev/null

if ! docker container inspect "$registry_name" >/dev/null 2>&1; then
    docker volume create marketplace_registry_data >/dev/null
    docker run -d --name "$registry_name" --restart unless-stopped \
        --network kind -p "127.0.0.1:${registry_port}:5000" \
        -v marketplace_registry_data:/var/lib/registry \
        registry:2 >/dev/null
else
    docker start "$registry_name" >/dev/null
    if ! docker inspect -f '{{range $name, $_ := .NetworkSettings.Networks}}{{println $name}}{{end}}' "$registry_name" | grep -Fxq kind; then
        docker network connect kind "$registry_name"
    fi
fi

for node in $(kind get nodes --name "$cluster_name"); do
    if ! docker exec "$node" containerd config dump 2>/dev/null |
        grep -Fq "config_path = '/etc/containerd/certs.d'"; then
        # Older Kind nodes do not set the CRI hosts directory. Keep their
        # original config and restart only containerd, without recreating Kind.
        docker exec "$node" sh -c '
            cp -n /etc/containerd/config.toml /etc/containerd/config.toml.before-local-registry
            cat >> /etc/containerd/config.toml <<CONFIG

[plugins."io.containerd.grpc.v1.cri".registry]
  config_path = "/etc/containerd/certs.d"
CONFIG
            systemctl restart containerd
        '
    fi
    directory="/etc/containerd/certs.d/localhost:${registry_port}"
    docker exec "$node" mkdir -p "$directory"
    printf '[host."http://%s:5000"]\n' "$registry_name" |
        docker exec -i "$node" cp /dev/stdin "$directory/hosts.toml"
    docker exec "$node" containerd config dump 2>/dev/null |
        grep -Fq "config_path = '/etc/containerd/certs.d'"
done

cat <<EOF | kubectl --context "kind-$cluster_name" apply -f -
apiVersion: v1
kind: ConfigMap
metadata:
  name: local-registry-hosting
  namespace: kube-public
data:
  localRegistryHosting.v1: |
    host: "localhost:${registry_port}"
    help: "https://kind.sigs.k8s.io/docs/user/local-registry/"
EOF

curl --fail --silent "http://127.0.0.1:${registry_port}/v2/" >/dev/null
echo "Local registry ready at localhost:${registry_port}"
