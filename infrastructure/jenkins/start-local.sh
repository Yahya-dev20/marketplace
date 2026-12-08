#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
env_file="$root/infrastructure/docker/.env"
if [ ! -f "$env_file" ]; then
    echo "Missing $env_file; start the local PostgreSQL setup first." >&2
    exit 1
fi
set -a
# This ignored file is created locally and contains the laboratory passwords.
source "$env_file"
set +a
: "${POSTGRES_PASSWORD:?POSTGRES_PASSWORD is required in $env_file}"
if [ -z "${JENKINS_ADMIN_PASSWORD:-}" ]; then
    JENKINS_ADMIN_PASSWORD=$(openssl rand -hex 16)
    printf '\nJENKINS_ADMIN_PASSWORD=%s\n' "$JENKINS_ADMIN_PASSWORD" >> "$env_file"
    chmod 600 "$env_file"
fi
export POSTGRES_PASSWORD JENKINS_ADMIN_PASSWORD
export JENKINS_DEMO_USERNAME JENKINS_DEMO_PASSWORD
if [ -n "${SONAR_TOKEN:-}" ]; then
    export SONAR_TOKEN
    SONARQUBE_ENABLED=true
else
    SONARQUBE_ENABLED=false
fi
export SONARQUBE_ENABLED

kind get clusters | grep -qx 'devops-marketplace'
docker network inspect docker_default >/dev/null
docker network inspect kind >/dev/null
if ! docker image inspect marketplace/jenkins:local >/dev/null 2>&1; then
    docker image build --pull=false -t marketplace/jenkins:local "$root/infrastructure/jenkins"
fi
docker volume create marketplace_jenkins_home >/dev/null

# Docker may inherit a host loopback resolver that containers cannot reach.
# Pass the current non-loopback resolver explicitly while keeping Docker's
# embedded DNS for names on docker_default and kind.
dns_args=()
dns_server=$(awk '$1 == "nameserver" && $2 !~ /^127\./ && $2 != "::1" { print $2; exit }' /etc/resolv.conf)
if [ -n "$dns_server" ]; then dns_args=(--dns "$dns_server"); fi

kind get kubeconfig --internal --name devops-marketplace |
    docker run --rm -i --user 0 \
        -v marketplace_jenkins_home:/var/jenkins_home \
        marketplace/jenkins:local \
        sh -c 'cat > /var/jenkins_home/kubeconfig-kind && mkdir -p /var/jenkins_home/init.groovy.d && cp /usr/share/jenkins/ref/init.groovy.d/01-marketplace.groovy /var/jenkins_home/init.groovy.d/01-marketplace.groovy && chown -R 1000:1000 /var/jenkins_home && chmod 600 /var/jenkins_home/kubeconfig-kind'

if docker container inspect jenkins >/dev/null 2>&1; then
    docker rm -f jenkins >/dev/null
fi
docker run -d --name jenkins --restart unless-stopped \
    --network docker_default \
    "${dns_args[@]}" \
    --group-add "$(stat -c %g /var/run/docker.sock)" \
    -p 127.0.0.1:8090:8080 \
    -v marketplace_jenkins_home:/var/jenkins_home \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -e POSTGRES_PASSWORD -e JENKINS_ADMIN_PASSWORD \
    -e JENKINS_DEMO_USERNAME -e JENKINS_DEMO_PASSWORD \
    -e SONAR_TOKEN -e SONARQUBE_ENABLED \
    -e JAVA_OPTS=-Djenkins.install.runSetupWizard=false \
    -e KUBECONFIG=/var/jenkins_home/kubeconfig-kind \
    marketplace/jenkins:local >/dev/null
docker network connect kind jenkins
echo "Jenkins starting at http://127.0.0.1:8090 (demo user: ${JENKINS_DEMO_USERNAME:-admin})."
echo "Account passwords are in $env_file."
