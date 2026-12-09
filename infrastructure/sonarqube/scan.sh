#!/usr/bin/env bash
set -euo pipefail

: "${SONAR_TOKEN:?SONAR_TOKEN is required}"
sonar_url=${SONAR_HOST_URL:-http://marketplace-sonarqube:9000}
for service in user-service catalog-service cart-service order-service notification-service api-gateway; do
    echo "Analyzing $service in SonarQube"
    (
        cd "backend/$service"
        sh ./mvnw -B org.sonarsource.scanner.maven:sonar-maven-plugin:5.2.0.4988:sonar \
            -Dsonar.host.url="$sonar_url" \
            -Dsonar.projectKey="devops-m-$service" \
            -Dsonar.qualitygate.wait=true
    )
done
(
    cd frontend
    npm exec --yes --package @sonar/scan@5.1.0 -- sonar-scanner-npm \
        -Dsonar.host.url="$sonar_url" \
        -Dsonar.projectKey=devops-m-frontend \
        -Dsonar.sources=src \
        -Dsonar.qualitygate.wait=true
)
