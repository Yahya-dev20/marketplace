Les commandes Docker Compose essentielles
Commande	Utilité
docker compose up -d	                      Démarrer tous les services
docker compose ps	                         Voir les conteneurs
docker compose logs -f	                    Voir les logs
docker compose restart cart-service	        Redémarrer Cart Service
docker compose stop	                        Arrêter les services sans les supprimer
docker compose down	                        Supprimer les conteneurs et le réseau Compose
docker compose up -d --force-recreate	    Recréer les conteneurs avec la configuration mise à jour











# ==========================================
# MARKETPLACE - START ALL APPLICATIONS
# ==========================================

$root = "C:\Users\YAHYA\Desktop\Projet Devops\Marketplace"

# 1. Start Docker containers
Write-Host "`nStarting PostgreSQL and Jenkins..." -ForegroundColor Cyan

docker start marketplace-postgres
docker start jenkins

Start-Sleep -Seconds 5

# 2. Start Spring Boot microservices
$services = @(
    @{ Name = "User Service"; Folder = "user-service"; Port = 8081; DB = $true },
    @{ Name = "Catalog Service"; Folder = "catalog-service"; Port = 8082; DB = $true },
    @{ Name = "Cart Service"; Folder = "cart-service"; Port = 8083; DB = $true },
    @{ Name = "Order Service"; Folder = "order-service"; Port = 8084; DB = $true },
    @{ Name = "Notification Service"; Folder = "notification-service"; Port = 8085; DB = $false },
    @{ Name = "API Gateway"; Folder = "api-gateway"; Port = 8080; DB = $false }
)

foreach ($service in $services) {

    $path = Join-Path $root "backend\$($service.Folder)"

    Write-Host "Starting $($service.Name)..." -ForegroundColor Yellow

    if ($service.DB) {
        $command = "Set-Location '$path'; `$env:DB_PASSWORD='1234'; .\mvnw.cmd spring-boot:run"
    }
    else {
        $command = "Set-Location '$path'; .\mvnw.cmd spring-boot:run"
    }

    Start-Process powershell.exe -ArgumentList "-NoExit", "-Command", $command

    Start-Sleep -Seconds 2
}

# 3. Start React frontend
Write-Host "`nStarting React Frontend..." -ForegroundColor Cyan

$frontend = Join-Path $root "frontend"

Start-Process powershell.exe -ArgumentList "-NoExit", "-Command", "Set-Location '$frontend'; npm run dev"

Write-Host "`n====================================" -ForegroundColor Green
Write-Host "ALL APPLICATIONS ARE STARTING!" -ForegroundColor Green
Write-Host "====================================" -ForegroundColor Green

Write-Host "`nFrontend: http://localhost:5173"
Write-Host "API Gateway: http://localhost:8080"
Write-Host "Jenkins: http://localhost:8090"






















# ==========================================
# MARKETPLACE - BUILD ALL PROJECTS
# ==========================================

$root = "C:\Users\YAHYA\Desktop\Projet Devops\Marketplace"

$services = @(
    "user-service",
    "catalog-service",
    "cart-service",
    "order-service",
    "notification-service",
    "api-gateway"
)

$success = @()
$failed = @()

# BACKEND

foreach ($service in $services) {

    $path = Join-Path $root "backend\$service"

    Write-Host "`n========== $service ==========" -ForegroundColor Cyan

    Push-Location $path

    & .\mvnw.cmd package -DskipTests

    if ($LASTEXITCODE -eq 0) {
        $success += $service
        Write-Host "[SUCCESS] $service" -ForegroundColor Green
    }
    else {
        $failed += $service
        Write-Host "[FAILED] $service" -ForegroundColor Red
    }

    Pop-Location
}

# FRONTEND

Write-Host "`n========== FRONTEND ==========" -ForegroundColor Cyan

Push-Location (Join-Path $root "frontend")

npm run build

if ($LASTEXITCODE -eq 0) {
    $success += "frontend"
}
else {
    $failed += "frontend"
}

Pop-Location

# FINAL REPORT

Write-Host "`n========== FINAL REPORT ==========" -ForegroundColor Cyan

Write-Host "Successful: $($success.Count)" -ForegroundColor Green
$success | ForEach-Object { Write-Host "[OK] $_" }

Write-Host "`nFailed: $($failed.Count)" -ForegroundColor Red
$failed | ForEach-Object { Write-Host "[ERROR] $_" }

if ($failed.Count -eq 0) {
    Write-Host "`nALL BUILDS SUCCESSFUL!" -ForegroundColor Green
}
else {
    Write-Host "`nSOME BUILDS FAILED!" -ForegroundColor Red
}
 











# ==========================================
# STOP ALL MARKETPLACE APPLICATIONS
# ==========================================

Write-Host "`nStopping Marketplace..." -ForegroundColor Cyan

# Stop Spring Boot microservices
Get-CimInstance Win32_Process |
Where-Object {
    $_.Name -match "java.exe" -and
    $_.CommandLine -match "spring-boot|marketplace"
} |
ForEach-Object {
    Stop-Process -Id $_.ProcessId -Force
}

# Stop React / Node.js
Get-Process node -ErrorAction SilentlyContinue |
Stop-Process -Force

# Stop Docker containers
docker stop marketplace-postgres jenkins

Write-Host "`nAll Marketplace applications stopped!" -ForegroundColor Green









































1. Démarrer PostgreSQL et Jenkins (Docker)
Dans PowerShell :
docker start marketplace-postgres


Démarre PostgreSQL sur le port 5432.
docker start jenkins


Démarre Jenkins sur le port 8090.

Vérifie les conteneurs :
docker ps


Pour vérifier PostgreSQL et ses bases :
docker exec marketplace-postgres psql -U postgres -l


2. Démarrer les 6 applications Spring Boot
Ouvre un terminal PowerShell différent pour chaque application. Laisse chaque terminal ouvert.
Terminal 1 — User Service (8081)
cd "C:\Users\YAHYA\Desktop\Projet Devops\marketplace\backend\user-service"
$env:DB_PASSWORD = "1234"
.\mvnw.cmd spring-boot:run


Terminal 2 — Catalog Service (8082)
cd "C:\Users\YAHYA\Desktop\Projet Devops\marketplace\backend\catalog-service"
$env:DB_PASSWORD = "1234"
.\mvnw.cmd spring-boot:run


Terminal 3 — Cart Service (8083)
cd "C:\Users\YAHYA\Desktop\Projet Devops\marketplace\backend\cart-service"
$env:DB_PASSWORD = "1234"
.\mvnw.cmd spring-boot:run


Terminal 4 — Order Service (8084)
cd "C:\Users\YAHYA\Desktop\Projet Devops\marketplace\backend\order-service"
$env:DB_PASSWORD = "1234"
.\mvnw.cmd spring-boot:run


Terminal 5 — Notification Service (8085)
cd "C:\Users\YAHYA\Desktop\Projet Devops\marketplace\backend\notification-service"
.\mvnw.cmd spring-boot:run


Terminal 6 — API Gateway (8080)
cd "C:\Users\YAHYA\Desktop\Projet Devops\marketplace\backend\api-gateway"
.\mvnw.cmd spring-boot:run



3. Démarrer le frontend React
Ouvre un septième terminal PowerShell :
cd "C:\Users\YAHYA\Desktop\Projet Devops\marketplace\frontend"
npm run dev


Ouvre Marketplace React.
4. Tester toutes les applications automatiquement
Ouvre un nouveau terminal PowerShell et exécute ce script :

$tests = @(
    @{ Name = "API Gateway"; Url = "http://localhost:8080/actuator/health" },
    @{ Name = "User Service"; Url = "http://localhost:8081/actuator/health" },
    @{ Name = "Catalog Service"; Url = "http://localhost:8082/actuator/health" },
    @{ Name = "Cart Service"; Url = "http://localhost:8083/actuator/health" },
    @{ Name = "Order Service"; Url = "http://localhost:8084/actuator/health" },
    @{ Name = "Notification Service"; Url = "http://localhost:8085/actuator/health" },
    @{ Name = "Frontend React"; Url = "http://localhost:5173" },
    @{ Name = "Jenkins"; Url = "http://localhost:8090/login" }
)

foreach ($test in $tests) {
    try {
        $response = Invoke-WebRequest `
            -Uri $test.Url `
            -TimeoutSec 10

        if ($response.StatusCode -eq 200) {
            Write-Host "[OK] $($test.Name)" -ForegroundColor Green
        }
        else {
            Write-Host "[WARN] $($test.Name) - HTTP $($response.StatusCode)" -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host "[ERROR] $($test.Name) - $($_.Exception.Message)" -ForegroundColor Red
    }
}



Résultat attendu si tout est démarré :
API Gateway

Port 8080

User Service

Port 8081

Catalog Service

Port 8082

Cart Service

Port 8083

Order Service

Port 8084

Notification Service

Port 8085

Frontend React

Port 5173

Jenkins

Port 8090

Exemple de résultats attendus, à vérifier sur ton ordinateur.
5. Tester les API via Gateway
Ces commandes vérifient que le Gateway redirige correctement les requêtes.

# Utilisateurs
Invoke-RestMethod "http://localhost:8080/api/users"

# Produits
Invoke-RestMethod "http://localhost:8080/api/catalog/products"

# Panier du client 1
Invoke-RestMethod "http://localhost:8080/api/carts/1"

# Commandes du client 1
Invoke-RestMethod "http://localhost:8080/api/orders/users/1"

# Notifications du client 1
Invoke-RestMethod "http://localhost:8080/api/notifications/users/1"



Si les cinq requêtes fonctionnent, la communication en lecture entre Gateway et les microservices est opérationnelle.
6. Tester la compilation et les tests du frontend
Dans le dossier frontend :
npm run lint


npm run test


npm run build


Ces commandes vérifient la qualité du code, les tests React et la compilation.
7. Vérifier Jenkins CI
Ouvre Pipeline Jenkins marketplace-ci.

Clique sur Build with Parameters ou Build Now, puis vérifie le résultat dans Console Output.

Récapitulatif des ports
Application	Port	URL
Frontend React	5173	React
API Gateway	8080	Gateway Health
User Service	8081	User Health
Catalog Service	8082	Catalog Health
Cart Service	8083	Cart Health
Order Service	8084	Order Health
Notification Service	8085	Notification Health
PostgreSQL	5432	Docker
Jenkins	8090	Jenkins































# Projet DevOps-M : Marketplace Multi-Vendeurs, Microservices, CI/CD et Kubernetes

**Intitulé initial :** Microservices Deployment & CI/CD Configuration in an AWS Cloud

**Application choisie :** Marketplace Multi-Vendeurs

**Environnement :** Kubernetes local (gratuit), avec possibilité de migration future vers AWS.

## 1. Objectif du projet

Développer une plateforme de commerce électronique multi-vendeurs basée sur une architecture microservices, puis automatiser ses tests, sa conteneurisation, son déploiement et sa supervision grâce aux outils DevOps.

L'application permettra aux vendeurs de gérer leurs boutiques et leurs produits, et aux clients de consulter des produits, passer des commandes et suivre leurs livraisons.

**Objectif final :** obtenir une application fonctionnelle, composée de 5 microservices, déployée sur Kubernetes local avec une pipeline CI/CD automatisée.

## 2. Architecture de l'application

La marketplace sera composée de **5 microservices développés avec Java et Spring Boot**.

| Microservice | Fonctionnalités |
|---|---|
| **1. User Service** | Gestion des utilisateurs, vendeurs, administrateurs et authentification |
| **2. Catalog Service** | Gestion des boutiques, produits, catégories et stocks |
| **3. Cart Service** | Gestion des paniers des clients |
| **4. Order Service** | Gestion des commandes, paiements simulés et livraisons |
| **5. Notification Service** | Gestion des notifications liées aux commandes et aux livraisons |

Les microservices communiqueront grâce à des API REST.

L'application comprendra également une interface web et un API Gateway permettant de centraliser les requêtes.

## 3. Technologies utilisées

| Technologie | Rôle |
|---|---|
| **Java / Spring Boot** | Développement des microservices |
| **Docker / Docker Compose** | Conteneurisation et exécution des services |
| **Git / GitHub** | Gestion du code source |
| **Jenkins** | Automatisation CI/CD |
| **Terraform** | Gestion de l'infrastructure locale avec du code |
| **Ansible** | Automatisation de la configuration |
| **Kubernetes (Minikube ou Kind)** | Déploiement et orchestration des microservices |
| **Prometheus** | Collecte des métriques |
| **Grafana** | Supervision et tableaux de bord |
| **Trivy** | Analyse des vulnérabilités |
| **SonarQube Community Build** | Analyse de la qualité et de la sécurité du code |

Les tests des microservices seront réalisés avec les outils de test Java adaptés à Spring Boot.

**Coût prévu : 0 DH**, grâce à l'utilisation d'outils gratuits dans un environnement local.

## 4. Étapes de réalisation

**Étape 1 — Développement**

Développer les cinq microservices et l'interface web de la marketplace.

**Étape 2 — Conteneurisation**

Créer les images Docker et configurer Docker Compose pour exécuter l'application en local.

**Étape 3 — Déploiement Kubernetes**

Déployer les microservices sur un cluster Kubernetes local avec Minikube ou Kind.

**Étape 4 — Automatisation CI/CD**

Configurer Jenkins pour automatiser les tests, l'analyse du code, la construction des images Docker et le déploiement.

**Étape 5 — Infrastructure**

Utiliser Terraform et Ansible pour automatiser la gestion et la configuration de l'environnement local.

**Étape 6 — Supervision et sécurité**

Configurer Prometheus, Grafana, Trivy et SonarQube pour surveiller et sécuriser l'application.

**Étape 7 — Tests et documentation**

Vérifier le fonctionnement de l'application et préparer le rapport final.

## 5. Résultats attendus

À la fin du projet, nous devons présenter :

1. Une **marketplace multi-vendeurs fonctionnelle**, avec une interface web.
2. Une architecture composée de **5 microservices Spring Boot**.
3. Des images et conteneurs Docker.
4. Une application déployée sur Kubernetes local.
5. Une pipeline CI/CD automatisée avec Jenkins.
6. Une infrastructure locale configurée avec Terraform et Ansible.
7. Un système de supervision avec Prometheus et Grafana.
8. Des tests automatisés et des analyses de sécurité avec Trivy et SonarQube.
9. Un rapport final présentant l'architecture, les configurations et les résultats.

## 6. Fonctionnement final du projet

**Modification du code → GitHub → Jenkins → Tests et sécurité → Docker → Kubernetes local → Application mise à jour.**

Prometheus et Grafana permettront de surveiller les microservices et de détecter les éventuels problèmes.

## 7. Évolution future vers AWS

Après validation du projet local, il sera possible de migrer progressivement vers AWS :

- **Kubernetes local → Amazon EKS**
- **Images Docker locales → Amazon ECR**
- **Terraform local → Infrastructure AWS**
- **Supervision locale → Intégration éventuelle d'Amazon CloudWatch**

Cette migration sera envisagée uniquement lorsqu'un environnement AWS financé sera disponible.

## 8. Conclusion

Ce projet consiste à développer une **marketplace multi-vendeurs composée de 5 microservices**, puis à mettre en place une chaîne DevOps complète pour automatiser son développement, ses tests, son déploiement, sa supervision et sa sécurité.

**La première version sera entièrement réalisée en local, avec des technologies gratuites et sans frais de cloud.**