
pipeline {

    agent any

    options {
        timestamps()
        disableConcurrentBuilds()
        buildDiscarder(logRotator(numToKeepStr: '10'))
        skipDefaultCheckout(true)
    }

    parameters {
        booleanParam(
            name: 'RUN_SECURITY_SCAN',
            defaultValue: false,
            description: 'Executer analyse OWASP'
        )
    }

    environment {
        POSTGRES_HOST = 'marketplace-postgres'
    }

    stages {

        // =====================================
        // 1. RECUPERER LE CODE DEPUIS GITHUB
        // =====================================

        stage('1 - Checkout GitHub') {
            steps {

                checkout scm

                sh 'pwd'
                sh 'ls -la'

                // Verifier le vrai dossier
                sh 'ls -la backend'

                echo 'Checkout GitHub OK'
            }
        }

        // =====================================
        // 2. VERIFIER LA STRUCTURE
        // =====================================

        stage('2 - Verification structure') {
            steps {

                dir('.') {

                    sh '''
                        set -e

                        for service in \
                            user-service \
                            catalog-service \
                            cart-service \
                            order-service \
                            notification-service \
                            api-gateway
                        do
                            echo "Verification : $service"

                            test -f "backend/$service/pom.xml"
                            test -f "backend/$service/mvnw"
                        done
                    '''
                }
            }
        }

        // =====================================
        // 3. VERIFIER JAVA ET GIT
        // =====================================

        stage('3 - Verification Java') {
            steps {

                sh 'java -version'
                sh 'git --version'

                echo 'Environnement Java OK'
            }
        }

        // =====================================
        // 4. COMPILATION JAVA
        // =====================================

        stage('4 - Compilation Java') {
            steps {

                dir('.') {

                    sh '''
                        set -e

                        for service in \
                            user-service \
                            catalog-service \
                            cart-service \
                            order-service \
                            notification-service \
                            api-gateway
                        do

                            echo "Compilation : $service"

                            (
                                cd "backend/$service"

                                sh ./mvnw -B \
                                    -DskipTests compile
                            )

                        done
                    '''
                }
            }
        }

        // =====================================
        // 5. QUALITE DU CODE : CHECKSTYLE
        // =====================================

        stage('5 - Analyse qualite Checkstyle') {
            steps {

                dir('.') {

                    sh '''
                        set -e

                        for service in \
                            user-service \
                            catalog-service \
                            cart-service \
                            order-service \
                            notification-service \
                            api-gateway
                        do

                            echo "Checkstyle : $service"

                            (
                                cd "backend/$service"

                                sh ./mvnw -B \
                                  org.apache.maven.plugins:maven-checkstyle-plugin:3.6.0:checkstyle
                            )

                        done
                    '''
                }
            }
        }

        // =====================================
        // 6. VERIFIER LES DEPENDANCES MAVEN
        // =====================================

        stage('6 - Verification dependances') {
            steps {

                dir('.') {

                    sh '''
                        set -e

                        for service in \
                            user-service \
                            catalog-service \
                            cart-service \
                            order-service \
                            notification-service \
                            api-gateway
                        do

                            echo "Dependances : $service"

                            (
                                cd "backend/$service"

                                sh ./mvnw -B dependency:tree
                            )

                        done
                    '''
                }
            }
        }

        // =====================================
        // 7. ANALYSE SECURITE OWASP
        // =====================================

        stage('7 - Analyse securite OWASP') {

            when {
                expression {
                    params.RUN_SECURITY_SCAN
                }
            }

            steps {

                dir('.') {

                    withCredentials([
                        string(
                            credentialsId: 'nvd-api-key',
                            variable: 'NVD_API_KEY'
                        )
                    ]) {

                        sh '''
                            set -e

                            for service in \
                                user-service \
                                catalog-service \
                                cart-service \
                                order-service \
                                notification-service \
                                api-gateway
                            do

                                echo "OWASP : $service"

                                (
                                    cd "backend/$service"

                                    sh ./mvnw -B \
                                      org.owasp:dependency-check-maven:13.0.0:check \
                                      -DnvdApiKeyEnvironmentVariable=NVD_API_KEY \
                                      -DdataDirectory=/var/jenkins_home/owasp-data \
                                      -DfailBuildOnCVSS=7 \
                                      -Dformat=HTML
                                )

                            done
                        '''
                    }
                }
            }
        }

        // =====================================
        // 8. TESTS UNITAIRES JUNIT
        // =====================================

        stage('8 - Tests unitaires') {
            steps {

                dir('.') {

                    withCredentials([
                        string(
                            credentialsId: 'marketplace-db-password',
                            variable: 'DB_PASSWORD'
                        )
                    ]) {

                        sh '''
                            set -e

                            for entry in \
                                user-service:user_db \
                                catalog-service:catalog_db \
                                cart-service:cart_db \
                                order-service:order_db \
                                notification-service:notification_db
                            do

                                service=${entry%%:*}
                                database=${entry#*:}

                                echo "Tests : $service"

                                (
                                    cd "backend/$service"

                                    SPRING_DATASOURCE_URL="jdbc:postgresql://$POSTGRES_HOST:5432/$database" \
                                    sh ./mvnw -B test
                                )

                            done

                            for service in \
                                api-gateway
                            do

                                echo "Tests : $service"

                                (
                                    cd "backend/$service"

                                    sh ./mvnw -B test
                                )

                            done
                        '''
                    }
                }
            }
        }

        // =====================================
        // 9. TEST INTEGRATION POSTGRESQL
        // =====================================

        stage('9 - Tests integration PostgreSQL') {
            steps {

                dir('backend/user-service') {

                    withCredentials([
                        string(
                            credentialsId: 'marketplace-db-password',
                            variable: 'DB_PASSWORD'
                        )
                    ]) {

                        sh '''
                            set -e

                            SPRING_DATASOURCE_URL="jdbc:postgresql://$POSTGRES_HOST:5432/user_db" \
                            sh ./mvnw -B \
                              org.apache.maven.plugins:maven-failsafe-plugin:3.6.0:integration-test \
                              org.apache.maven.plugins:maven-failsafe-plugin:3.6.0:verify
                        '''
                    }
                }
            }
        }

        // =====================================
        // 10. GENERATION DES FICHIERS JAR
        // =====================================

        stage('10 - Packaging JAR') {
            steps {

                dir('.') {

                    sh '''
                        set -e

                        for service in \
                            user-service \
                            catalog-service \
                            cart-service \
                            order-service \
                            notification-service \
                            api-gateway
                        do

                            echo "Packaging : $service"

                            (
                                cd "backend/$service"

                                sh ./mvnw -B \
                                    -DskipTests package
                            )

                        done
                    '''
                }
            }
        }
        
        // =====================================
        // 11. INSTALLATION FRONTEND
        // =====================================

        stage('11 - Installation Frontend') {
            steps {
                dir('frontend') {
                    script {
                        if (sh(script: 'command -v node >/dev/null && command -v npm >/dev/null', returnStatus: true) != 0) {
                            def nodeBin = "${env.JENKINS_HOME}/tools/jenkins.plugins.nodejs.tools.NodeJSInstallation/nodejs-24/bin"
                            if (!fileExists("${nodeBin}/node") || !fileExists("${nodeBin}/npm")) {
                                error('Node.js est absent. Utiliser l’image Jenkins CD du dépôt ou installer nodejs-24 dans Jenkins.')
                            }
                            env.PATH = "${nodeBin}:${env.PATH}"
                        }
                    }
                    sh '''
                        node --version
                        npm --version
                        npm ci
                    '''
                }
            }
        }

        // =====================================
        // 12. QUALITE FRONTEND
        // =====================================

        stage('12 - Analyse qualite Frontend') {
            steps {
                dir('frontend') {
                    sh 'npm run lint'
                }
            }
        }

        // =====================================
        // 13. TESTS FRONTEND
        // =====================================

        stage('13 - Tests Frontend') {
            steps {
                dir('frontend') {
                    sh 'npm run test'
                }
            }
        }

        // =====================================
        // 14. BUILD FRONTEND
        // =====================================

        stage('14 - Build Frontend') {
            steps {
                dir('frontend') {
                    sh 'npm run build'
                }
            }
        }

        stage('Securite dependances Frontend') {
            steps {
                dir('frontend') {
                    sh 'npm audit --audit-level=high'
                }
            }
        }

        stage('SonarQube analysis') {
            when { expression { env.SONARQUBE_ENABLED == 'true' } }
            steps {
                withCredentials([string(credentialsId: 'sonarqube-token', variable: 'SONAR_TOKEN')]) {
                    sh 'bash infrastructure/sonarqube/scan.sh'
                }
            }
        }

        stage('15 - Docker Build') {
            steps {
                dir('.') { sh 'bash infrastructure/jenkins/deploy.sh build' }
            }
        }

        stage('Trivy image scan') {
            steps {
                sh 'bash infrastructure/jenkins/scan-images.sh'
            }
        }

        stage('16 - Push images to local registry') {
            steps {
                dir('.') { sh 'bash infrastructure/jenkins/deploy.sh push' }
            }
        }

        stage('17 - Verify registry pull in Kind') {
            steps {
                dir('.') { sh 'bash infrastructure/jenkins/deploy.sh verify-registry' }
            }
        }

        stage('18 - Deploy Kubernetes') {
            steps {
                dir('.') { sh 'bash infrastructure/jenkins/deploy.sh deploy' }
            }
        }

    }

    // =====================================
    // RAPPORTS ET RESULTATS
    // =====================================

    post {

        always {

            junit(
                testResults: 'backend/**/target/surefire-reports/TEST-*.xml,backend/**/target/failsafe-reports/TEST-*.xml',
                allowEmptyResults: true,
                skipPublishingChecks: true
            )

            archiveArtifacts(
                artifacts: 'backend/**/target/site/checkstyle.html,backend/**/target/dependency-check-report.html,backend/**/target/*.jar,reports/trivy/*.json',
                allowEmptyArchive: true
            )
        }

        success {
            echo 'SUCCESS : CI/CD DevOps-M terminee.'
        }

        failure {
            echo 'FAILURE : verifier Console Output.'
        }
    }
}
