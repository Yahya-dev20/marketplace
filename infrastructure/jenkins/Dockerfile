FROM node:24-bookworm-slim AS node-runtime
FROM docker:29-cli AS docker-cli
FROM kindest/node:v1.37.0 AS kubectl
FROM jenkins/jenkins:lts-jdk21

USER root
COPY --from=node-runtime /usr/local/bin/node /usr/local/bin/node
COPY --from=node-runtime /usr/local/lib/node_modules /usr/local/lib/node_modules
RUN ln -s /usr/local/lib/node_modules/npm/bin/npm-cli.js /usr/local/bin/npm
COPY --from=docker-cli /usr/local/bin/docker /usr/local/bin/docker
COPY --from=docker-cli /usr/local/libexec/docker/cli-plugins/docker-buildx /usr/local/libexec/docker/cli-plugins/docker-buildx
COPY --from=kubectl /usr/bin/kubectl /usr/local/bin/kubectl
RUN jenkins-plugin-cli --plugins \
    workflow-aggregator git credentials-binding plain-credentials junit timestamper
COPY init.groovy.d/ /usr/share/jenkins/ref/init.groovy.d/
USER jenkins
