
# Etape 1 : construire le JAR avec Java 21
FROM eclipse-temurin:21-jdk AS build

WORKDIR /app

COPY . .

RUN sh ./mvnw -B -DskipTests package

RUN cp target/*.jar /app.jar

# Etape 2 : executer uniquement le JAR
FROM eclipse-temurin:21-jre

WORKDIR /app

COPY --from=build /app.jar app.jar

EXPOSE 8084

ENTRYPOINT ["java", "-jar", "app.jar"]
