# DevOps-M: local marketplace CI/CD laboratory

DevOps-M is an ENSAH Cloud Computing & DevOps project. Five Spring Boot services, a Spring Cloud Gateway, a React frontend, and PostgreSQL provide the application used to demonstrate a local, zero-cost delivery pipeline.

```mermaid
flowchart LR
  GitHub[GitHub main] -->|SCM polling, about 2 min| Jenkins
  Jenkins --> CI[Maven, JUnit, Checkstyle, frontend tests, lint, npm audit]
  CI --> Sonar[SonarQube when configured]
  Sonar --> Docker[Seven Docker images: ci-BUILD_NUMBER]
  Docker --> Trivy[Trivy image scan]
  Trivy --> Registry[Local registry on 127.0.0.1:5001]
  Registry --> Kind[Kind: Kubernetes Deployments and catalog HPA]
  Kind --> Monitoring[Prometheus, Blackbox Exporter, Grafana]
  Kind --> DB[(PostgreSQL PVC)]
```

The registry runs on the Docker `kind` network and publishes only to host loopback. Kind containerd maps `localhost:5001` to that container. Jenkins uses the host Docker socket to push and Kubernetes uses its registry mapping to pull. The old deployment is retained until a one-off Pod proves the new tag can be pulled.

## Requirements and first startup

Linux: Docker, Kind, kubectl, Java 21, Node/npm, Terraform, Ansible, and Python 3. Keep enough disk space for seven images, Trivy data, and the optional SonarQube stack. Commands below run from the repository root. The existing cluster and volumes should be reused.

1. Create the ignored `infrastructure/docker/.env` with `POSTGRES_PASSWORD` and `DEMO_SELLER_PASSWORD`; run `chmod 600 infrastructure/docker/.env`. Add demo account variables if desired. Never commit this file.
2. Run `docker compose --env-file infrastructure/docker/.env -f infrastructure/docker/compose.yaml up -d postgres` for the CI test database.
3. On a **new machine only**, create Kind with `terraform -chdir=infrastructure/terraform init` and `terraform -chdir=infrastructure/terraform apply`. Do not apply Terraform against a manually created cluster lacking matching Terraform state.
4. Build backend JARs with `sh ./mvnw -B -DskipTests package` in each of the six `backend/*` service directories. Run `npm ci && npm run build` in `frontend`. Then run `bash infrastructure/jenkins/bootstrap-images.sh` for the seven `:1.0` images. On an existing setup, keep the current images and data.
5. Run `bash infrastructure/registry/start-local.sh` and `bash infrastructure/metrics/start-local.sh`. The latter mirrors the pinned Metrics Server 0.9.1 image through the local registry because the Kind node may lack external DNS.
6. Run `ansible-playbook -i localhost, infrastructure/ansible/local.yml` to configure the namespace, database Secret, application, registry, Metrics Server, HPA, and monitoring. The playbook preserves existing deployment images and PostgreSQL storage. It can be rerun.
7. Run `bash infrastructure/jenkins/start-local.sh`; Jenkins is at <http://127.0.0.1:8090/>. The `marketplace-ci` job polls GitHub `main` about every two minutes. Jenkins credentials and the internal Kind kubeconfig are stored in its Docker volume.

For this workstation's existing cluster, check `kind get clusters`, `docker ps`, and `kubectl --context kind-devops-marketplace -n marketplace get deploy,pvc` before running any setup step. The registry configuration script updates containerd inside the existing Kind node, with a backup at `/etc/containerd/config.toml.before-local-registry`; it does not recreate the cluster.

## Pipeline and quality checks

`Jenkinsfile` compiles and tests Java, runs Checkstyle and PostgreSQL integration tests, runs frontend lint/tests/build and `npm audit --audit-level=high`, then builds seven `ci-<Jenkins build number>` images. Trivy 0.77.0 scans each image before any push; fixable HIGH or CRITICAL findings fail the build. JSON reports are archived. Jenkins pushes all seven images to the local registry, confirms their manifests and performs a real Kubernetes pull, then changes the seven deployment images and waits for rollouts and an application smoke test. The optional OWASP stage is outside the final demonstration.

SonarQube uses `infrastructure/sonarqube/start-local.sh` and the existing `scan.sh`. It requires at least 10% free disk under the script's safety check. After starting <http://127.0.0.1:9000/>, create a token under **My Account → Security**, save it as `SONAR_TOKEN` in the ignored `.env`, and rerun `bash infrastructure/jenkins/start-local.sh`. Jenkins stores the token as a Secret text credential. The next build analyzes six Java projects and the React frontend and waits for each Quality Gate. Until this has run, do not claim a passed SonarQube gate.

## Kubernetes scaling and verification

The committed manifests request two frontend pods, two gateway pods, two catalog pods, one pod for each other application service, and one PostgreSQL pod. The catalog HPA targets 60% CPU with a range of 2–4 replicas. Metrics Server is local and uses `--kubelet-insecure-tls` for Kind's self-signed kubelet certificate. This is a single-node Kind cluster; replicated pods demonstrate application-level replacement, not node-level high availability.

```sh
kubectl --context kind-devops-marketplace top nodes
kubectl --context kind-devops-marketplace top pods -n marketplace
kubectl --context kind-devops-marketplace -n marketplace get deploy,hpa
bash infrastructure/metrics/load-catalog.sh 150 8
kubectl --context kind-devops-marketplace -n marketplace describe hpa catalog-service
```

Run the HPA query during load and again after load stops and its 60-second downscale stabilization window. The traffic script only calls `127.0.0.1` through `kubectl port-forward`, lasts at most 240 seconds, and uses at most 16 workers.

For a self-healing demo, start `kubectl --context kind-devops-marketplace -n marketplace port-forward svc/frontend 18080:80` in one terminal, then delete one of the two frontend pods in another terminal. `kubectl --context kind-devops-marketplace -n marketplace rollout status deploy/frontend` should return with two ready pods while <http://127.0.0.1:18080/> remains reachable. Exact commands are in [DEMO.md](DEMO.md).

## Registry and monitoring checks

```sh
curl --fail http://127.0.0.1:5001/v2/
curl --fail http://127.0.0.1:5001/v2/_catalog
curl --fail http://127.0.0.1:5001/v2/marketplace/frontend/tags/list
kubectl --context kind-devops-marketplace -n marketplace get deployments -o 'custom-columns=APP:.metadata.name,IMAGE:.spec.template.spec.containers[0].image,READY:.status.readyReplicas'
kubectl --context kind-devops-marketplace -n marketplace get events --sort-by=.lastTimestamp
```

For the web interfaces, run these commands in separate terminals:

```sh
kubectl --context kind-devops-marketplace -n marketplace port-forward svc/frontend 18080:80
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/grafana 13000:3000
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/prometheus 19090:9090
```

Open the marketplace at <http://127.0.0.1:18080/>, Grafana at <http://127.0.0.1:13000/>, and Prometheus at <http://127.0.0.1:19090/>. Grafana credentials are in the ignored `.env`. Prometheus query `probe_success{job=~"marketplace-.*"}` should report healthy probes as `1`. To seed fictional demo data, export `DEMO_SELLER_PASSWORD` from `.env` and run `python scripts/seed_demo.py`.

## Troubleshooting and safe cleanup

- If Docker is stopped, run `sudo systemctl start docker`, then recheck Kind and Jenkins. A missing port-forward makes `127.0.0.1:18080` unreachable even when the pods are healthy.
- If Jenkins SCM polling reports `Could not resolve host: github.com`, check `docker exec jenkins getent hosts github.com` and rerun `bash infrastructure/jenkins/start-local.sh`. The launcher passes the host's non-loopback DNS server into the Jenkins container and keeps the Jenkins volume.
- If Kind cannot pull an external Metrics Server image, run `bash infrastructure/metrics/start-local.sh`; it pushes the pinned image to the local registry. For an application `ImagePullBackOff`, inspect pod events and `curl` the registry tags and manifest before changing deployments.
- If HPA shows `<unknown>`, check `kubectl top nodes`, `kubectl top pods -n marketplace`, and `kubectl -n kube-system logs deploy/metrics-server`.
- If a Jenkins build fails, read its Console Output for the exact stage. A missing `marketplace/*:1.0` base image can be rebuilt with `bootstrap-images.sh` after packaging, or restored from an existing Kind node without deleting its cluster.
- If disk is below 10% free, SonarQube's startup script intentionally stops. Free space deliberately and preserve Docker volumes; `docker system prune --volumes`, `kind delete cluster`, and `terraform destroy` would remove data or the working cluster.
- Stop demo port-forwards with Ctrl-C and stop bounded traffic by waiting for it to finish. To stop only SonarQube, use `docker compose --env-file infrastructure/docker/.env -f infrastructure/sonarqube/compose.yaml down` (without `-v`). Do not remove PostgreSQL, registry, Jenkins, or Kind volumes for routine cleanup.

No AWS resources or paid services are used. EKS/ECR migration remains future work.
