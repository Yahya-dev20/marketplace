ARG BASE_IMAGE=marketplace/user-service:1.0
FROM ${BASE_IMAGE}
COPY app.jar /app/app.jar
