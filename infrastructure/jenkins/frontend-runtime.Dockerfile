ARG BASE_IMAGE=marketplace/frontend:1.0
FROM ${BASE_IMAGE}
RUN apk --no-cache upgrade
RUN find /usr/share/nginx/html -mindepth 1 -delete
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY dist/ /usr/share/nginx/html/
