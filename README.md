# DevOps-M - Marketplace Multi-Vendeurs

Projet DevOps avec 5 microservices Spring Boot.

Technologies :
- Java 21 / Spring Boot
- React / TypeScript
- PostgreSQL
- Docker / Kubernetes
- Jenkins / Terraform / Ansible
- Prometheus / Grafana

## Pipeline Jenkins

Le job `marketplace-ci` suit `main` et charge `Jenkinsfile` depuis la racine Git. Il utilise la base Docker `marketplace-postgres` sur le réseau `marketplace-ci` pour la CI. PostgreSQL dans Kind sert à l’application déployée.

Initialiser la base de CI avec `user_db`, `catalog_db`, `cart_db`, `order_db` et `notification_db`. Jenkins utilise la credential `marketplace-db-password` de type **Secret text**.

Après la CI, le pipeline construit les sept images applicatives sous le tag `ci-<numéro du build>`. Il importe les images dans le nœud `devops-marketplace-control-plane`, met à jour les Deployments du namespace `marketplace`, attend leurs rollouts, puis appelle le catalogue depuis le pod frontend. Le Deployment PostgreSQL est géré séparément.

Le CD intègre directement les JAR et le dossier `frontend/dist` produits par la CI. Les images locales `marketplace/<composant>:1.0` servent de bases d’exécution. Sur un nouveau poste, compiler les six JAR avec `./mvnw -B -DskipTests package` dans chaque service, construire le frontend avec `npm ci && npm run build`, puis lancer `bash infrastructure/jenkins/bootstrap-images.sh` depuis la racine du dépôt. Pour actualiser Java ou Nginx, reconstruire ces images de base et utiliser un nouveau `CD_BASE_TAG`.

L’image Jenkins de laboratoire se construit depuis `infrastructure/jenkins`. Le conteneur monte `jenkins_home` sur `/var/jenkins_home` et le socket du moteur Docker, conserve le réseau `marketplace-ci`, et rejoint le réseau `kind`. Configure le GID numérique du socket comme groupe supplémentaire du conteneur. Le kubeconfig interne de Kind est disponible dans Jenkins sous `/var/jenkins_home/kubeconfig-kind`, avec lecture limitée à l’utilisateur Jenkins. Cet accès Docker et Kubernetes est réservé au laboratoire local.

## Demo data

The repeatable `scripts/seed_demo.py` script creates fictional sellers, shops, categories, and products through the HTTP API. Set `DEMO_SELLER_PASSWORD` in your environment, forward `svc/frontend` to local port `18080`, then run `python scripts/seed_demo.py` from the repository root. The password is stored only in the ignored `infrastructure/docker/.env` file on this machine. If user ID 1 already belongs to someone else, the script leaves that account untouched and skips demo cart and order data.

## Démonstration

1. Dans Jenkins, ouvrir le build du job `marketplace-ci` et relever son numéro, le commit Git et le résultat des stages Docker Build, Load images into Kind et Deploy Kubernetes.
2. Dans PowerShell, comparer le numéro du build aux tags des sept Deployments.

   ```powershell
   kubectl --context kind-devops-marketplace -n marketplace get deployments -o 'custom-columns=APP:.metadata.name,IMAGE:.spec.template.spec.containers[0].image,READY:.status.readyReplicas'
   kubectl --context kind-devops-marketplace -n marketplace exec deploy/frontend -- wget -qO- http://127.0.0.1/api/catalog/products
   ```

3. Ouvrir l’application depuis Windows avec `kubectl --context kind-devops-marketplace -n marketplace port-forward svc/frontend 18080:80`, puis visiter `http://localhost:18080/`. Présenter l’accueil et le catalogue. Pour démontrer le déclenchement automatique, rapprocher un changement visible poussé sur `main` du build détecté par Poll SCM et du résultat affiché.

## Supervision locale

Le manifeste `infrastructure/monitoring/monitoring.yaml` installe Prometheus, Blackbox Exporter et Grafana dans `marketplace-monitoring`. Créer dans ce namespace le Secret `grafana-admin` avec une clé `password`, puis appliquer le manifeste. Le tableau de bord provisionné mesure la disponibilité HTTP de l’application et des API, la connexion TCP à PostgreSQL et la latence des sondes. Les données de monitoring sont éphémères.

```powershell
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/grafana 13000:3000
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/prometheus 19090:9090
```

Exécuter les commandes dans deux terminaux. Grafana est accessible sur `http://localhost:13000/` avec l’utilisateur `admin`. Le tableau de bord **Marketplace — disponibilité et temps de réponse** utilise la source Prometheus déjà déclarée. Dans Prometheus, `probe_success{job=~"marketplace-.*"}` retourne `1` pour une sonde réussie.
