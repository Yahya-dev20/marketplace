FROM docker:29-cli AS docker-cli
FROM kindest/node:v1.37.0 AS kubectl
FROM jenkins/jenkins:lts-jdk21

USER root
COPY --from=docker-cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker-cli /usr/local/libexec/docker/cli-plugins/docker-buildx /usr/local/libexec/docker/cli-plugins/docker-buildx
COPY --from=kubectl /usr/bin/kubectl /usr/local/bin/kubectl
USER jenkins
