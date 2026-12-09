# DevOps-M — Démonstration orale (cluster local)

Ce guide se lance depuis la racine du dépôt. Ouvrir quatre terminaux avant la présentation. Les identifiants Jenkins et Grafana sont dans `infrastructure/docker/.env` (fichier local ignoré par Git) ; ne pas afficher les mots de passe à l'écran.

## 1. Préparer les terminaux

Terminal 1 :

```sh
kubectl --context kind-devops-marketplace -n marketplace port-forward svc/frontend 18080:80
```

Terminal 2 :

```sh
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/grafana 13000:3000
```

Terminal 3 :

```sh
kubectl --context kind-devops-marketplace -n marketplace-monitoring port-forward svc/prometheus 19090:9090
```

Terminal 4 : garder ouvert pour les commandes suivantes. Dans le navigateur, préparer les onglets GitHub, Jenkins (`http://127.0.0.1:8090/`), la marketplace (`http://127.0.0.1:18080/`), Grafana (`http://127.0.0.1:13000/`) et Prometheus (`http://127.0.0.1:19090/`). Si SonarQube a réellement été exécuté, ouvrir aussi `http://127.0.0.1:9000/`.

## 2. Montrer l'état initial

```sh
docker ps --format '{{.Names}} {{.Status}}'
kubectl --context kind-devops-marketplace get nodes
kubectl --context kind-devops-marketplace -n marketplace get deploy,pvc,hpa
kubectl --context kind-devops-marketplace top nodes
kubectl --context kind-devops-marketplace top pods -n marketplace
```

À dire : « Une base PostgreSQL possède un volume persistant. Le frontal et la passerelle ont deux réplicas ; le catalogue est géré par un HPA de deux à quatre réplicas. Le cluster Kind n'a qu'un nœud : nous démontrons le remplacement d'un pod, pas la tolérance à la panne du nœud. »

## 3. Montrer GitHub → Jenkins → registre → Kubernetes

1. Dans GitHub, montrer le dernier commit sur `main`. Dans Jenkins, ouvrir le job `marketplace-ci`, son dernier build et **Console Output**. Montrer la révision Git et le déclencheur SCM polling. Un `git push` est détecté lors de l'interrogation suivante (environ deux minutes).
2. Dans les étapes Jenkins, montrer compilation, Checkstyle, tests JUnit et PostgreSQL, tests/lint/audit frontend. Montrer l'étape SonarQube **seulement si elle a été exécutée** et son Quality Gate réel.
3. Montrer Docker Build, Trivy, Push images to local registry, Verify registry pull in Kind, Deploy Kubernetes, puis le statut du build. Ouvrir les rapports Trivy archivés.
4. Dans le terminal, remplacer `N` par le numéro du build Jenkins réussi :

```sh
curl --fail http://127.0.0.1:5001/v2/
curl --fail http://127.0.0.1:5001/v2/_catalog
curl --fail http://127.0.0.1:5001/v2/marketplace/frontend/tags/list
curl --fail --head --header 'Accept: application/vnd.oci.image.manifest.v1+json' http://127.0.0.1:5001/v2/marketplace/frontend/manifests/ci-N
kubectl --context kind-devops-marketplace -n marketplace get deployments -o 'custom-columns=APP:.metadata.name,IMAGE:.spec.template.spec.containers[0].image,READY:.status.readyReplicas'
```

À dire : « Trivy vérifie les sept images avant publication. Jenkins les pousse dans un registre Docker local accessible uniquement depuis cette machine et le réseau Kind. Il vérifie qu'un pod peut tirer l'image avant de changer les Deployments. Le tag `ci-N` relie le build Jenkins aux images déployées. »

## 4. Montrer l'autoscaling

Avant le test, vérifier que l'HPA est revenu à deux réplicas :

```sh
kubectl --context kind-devops-marketplace -n marketplace get hpa catalog-service
kubectl --context kind-devops-marketplace -n marketplace get deploy catalog-service
```

Lancer une charge bornée et locale (150 secondes, 8 travailleurs) :

```sh
bash infrastructure/metrics/load-catalog.sh 150 8
```

Pendant l'exécution, dans un autre terminal :

```sh
kubectl --context kind-devops-marketplace -n marketplace get hpa catalog-service
kubectl --context kind-devops-marketplace -n marketplace get deploy catalog-service
kubectl --context kind-devops-marketplace top pods -n marketplace
```

Après l'arrêt du script et la fenêtre de stabilisation (60 secondes), répéter `get hpa` et `get deploy`. À dire : « Metrics Server fournit la consommation CPU ; l'HPA augmente le nombre de pods quand la cible de 60 % est dépassée, puis redescend au minimum de deux une fois la charge terminée. » Si le nombre ne change pas pendant la présentation, montrer les valeurs CPU et les événements `kubectl describe hpa catalog-service` ; ne pas inventer de résultat.

## 5. Montrer l'auto-réparation

Le terminal 1 doit garder le port-forward du Service frontend actif. Dans le terminal 4 :

```sh
curl --fail --output /dev/null --write-out 'HTTP %{http_code}\n' http://127.0.0.1:18080/
kubectl --context kind-devops-marketplace -n marketplace get pods -l app=frontend
pod=$(kubectl --context kind-devops-marketplace -n marketplace get pods -l app=frontend -o jsonpath='{.items[0].metadata.name}')
kubectl --context kind-devops-marketplace -n marketplace delete pod "$pod" --wait=false
curl --fail --output /dev/null --write-out 'HTTP %{http_code}\n' http://127.0.0.1:18080/
kubectl --context kind-devops-marketplace -n marketplace rollout status deploy/frontend --timeout=120s
kubectl --context kind-devops-marketplace -n marketplace get pods -l app=frontend
```

À dire : « Le Deployment maintient deux pods. Quand j'en supprime un, Kubernetes en crée un autre ; le Service continue à diriger les requêtes vers le pod disponible. » Lors de l'essai du 8 décembre 2026, les réponses avant, pendant et après la suppression étaient `HTTP 200` et le Deployment est revenu à 2/2.

## 6. Montrer la supervision et conclure

Dans Prometheus, exécuter `probe_success{job=~"marketplace-.*"}`. Montrer les panneaux Grafana **uniquement si les métriques sont actuelles**. Terminer sur la marketplace et le statut Jenkins.

Phrase de conclusion : « Une modification poussée sur GitHub déclenche notre chaîne locale Jenkins. Les tests, l'analyse Trivy, le registre, le déploiement Kubernetes, l'autoscaling et la supervision sont vérifiables. Le service SonarQube n'est à présenter comme exécuté que si son analyse et son Quality Gate sont visibles. AWS et la haute disponibilité du nœud ne font pas partie de cette démonstration. »

## En cas de problème

- Port 18080 inaccessible : vérifier que le port-forward du terminal 1 fonctionne et que `kubectl -n marketplace get deploy frontend` affiche `2/2`.
- HPA avec cible inconnue : vérifier `kubectl top nodes`, `kubectl top pods -n marketplace` et les logs de Metrics Server.
- Registre inaccessible : `docker ps --filter name=kind-registry`, puis `bash infrastructure/registry/start-local.sh`.
- Jenkins en échec : lire le stage précis dans Console Output ; ne pas annoncer un déploiement réussi si le build a échoué.
- Ne pas supprimer le cluster Kind, les volumes PostgreSQL, Jenkins ou le registre avant la présentation.
