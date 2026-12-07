# DevOps-M: multi-vendor marketplace

DevOps-M is a local, zero-cost cloud and DevOps laboratory. The marketplace has five Spring Boot microservices, an API gateway, a React frontend, and PostgreSQL. The main deliverable is the automated path from a GitHub push to a tested, scanned deployment in Kind, with monitoring.

## Local setup (Linux)

Requirements: Docker, Kind, kubectl, Java 21, Node 24, Terraform, and Ansible. Keep at least 10% of the disk free before starting SonarQube. Use the repository root for commands unless a directory is specified.

1. Create `infrastructure/docker/.env` with `POSTGRES_PASSWORD` and `DEMO_SELLER_PASSWORD`, using strong random values, and run `chmod 600 infrastructure/docker/.env`. This file is ignored by Git.
2. Start the CI database: `docker compose --env-file infrastructure/docker/.env -f infrastructure/docker/compose.yaml up -d postgres`.
3. On a **new machine only**, create Kind with `cd infrastructure/terraform && terraform init && terraform apply`. Terraform creates `devops-marketplace` from `kindest/node:v1.37.0`. This checkout already had a manually created cluster; do not apply Terraform over that cluster or delete it just to obtain Terraform state. The `.terraform.lock.hcl` file is committed; Terraform state stays local and ignored.
4. Build each backend JAR with `sh ./mvnw -B -DskipTests package` in its service directory. In `frontend`, run `npm ci && npm run build`. Then, from the repository root, run `bash infrastructure/jenkins/bootstrap-images.sh` to build fresh base images for the seven components.
5. Run `ansible-playbook -i localhost, infrastructure/ansible/local.yml`. It loads the seven locally built images into Kind, then configures the marketplace namespace, database Secret, application manifests, and Prometheus/Grafana on the named Kind context. It can be rerun safely.
6. Run `bash infrastructure/jenkins/start-local.sh`. Jenkins starts at <http://127.0.0.1:8090/>. Set `JENKINS_DEMO_USERNAME` and `JENKINS_DEMO_PASSWORD` in the ignored `.env` file to create a demo login. The separate `admin` password is generated in that file. The `marketplace-ci` job polls GitHub `main` every two minutes.

The Jenkins container uses the host Docker socket and an internal Kind kubeconfig for this local laboratory. Keep those credentials and the `.env` file private.

## Pipeline and security

`Jenkinsfile` runs Java compilation, Checkstyle, Maven tests and integration tests, frontend lint/tests/build, and `npm audit --audit-level=high`. It builds seven `ci-<build number>` images, scans each with Trivy 0.77.0, imports them into Kind, and updates Kubernetes Deployments. Trivy writes JSON reports to Jenkins build artifacts and blocks deployment on **fixable high or critical** vulnerabilities. Its vulnerability databases are cached in the `marketplace_trivy_cache` Docker volume. The optional OWASP dependency-check stage requires an NVD API key and the `RUN_SECURITY_SCAN` build parameter.

SonarQube is available as an additional local quality gate. Run `bash infrastructure/sonarqube/start-local.sh` when the disk has at least 10% free. Open <http://127.0.0.1:9000/>, complete the initial admin setup, and create an analysis token in **My Account → Security**. Save it as `SONAR_TOKEN=...` in `infrastructure/docker/.env`, then rerun `bash infrastructure/jenkins/start-local.sh` so Jenkins stores it as a Secret text credential. From then on, GitHub-triggered builds automatically analyze all six Java projects and the frontend and wait for their SonarQube quality gates. Without a configured token, the SonarQube stage is skipped. SonarQube uses its own PostgreSQL database on the local Docker network; no cloud account is needed.

## Monitoring and demo data

`bash infrastructure/monitoring/start-local.sh` is also available independently of Ansible. It installs Prometheus, Blackbox Exporter, and Grafana into `marketplace-monitoring`. Run these commands in separate terminals:

```sh
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/grafana 13000:3000
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/prometheus 19090:9090
kubectl --context kind-devops-marketplace -n marketplace port-forward svc/frontend 18080:80
```

Open <http://127.0.0.1:13000/> with `GRAFANA_ADMIN_USER` and `GRAFANA_ADMIN_PASSWORD` from `.env`. Prometheus is at <http://127.0.0.1:19090/>; the query `probe_success{job=~"marketplace-.*"}` should show healthy targets as `1`. The marketplace is at <http://127.0.0.1:18080/>.

To seed fictional demo sellers, shops, categories, and products, export `DEMO_SELLER_PASSWORD` from your local `.env` and run `python scripts/seed_demo.py`. The script is repeatable and avoids overwriting an existing user ID 1.

## Final demonstration

Push a visible code change to GitHub `main`. Show that Jenkins detects the revision, passes tests and scans, builds seven images, and deploys the same `ci-<build number>` tag to Kind. Check the deployed images with:

```sh
kubectl --context kind-devops-marketplace -n marketplace get deployments -o 'custom-columns=APP:.metadata.name,IMAGE:.spec.template.spec.containers[0].image,READY:.status.readyReplicas'
```

Show the updated marketplace, the Jenkins build artifacts, and the Grafana dashboards. This proves the local CI/CD and observability workflow; migration to AWS EKS/ECR remains future work.
