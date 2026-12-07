FROM eclipse-temurin:21-jre-alpine

RUN apk --no-cache upgrade

WORKDIR /app
COPY app.jar app.jar

ENTRYPOINT ["java", "-jar", "app.jar"]
