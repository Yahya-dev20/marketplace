ARG BASE_IMAGE=marketplace/user-service:1.0
FROM ${BASE_IMAGE}
RUN apk --no-cache upgrade
COPY app.jar /app/app.jar
