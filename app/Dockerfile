# CV site served by nginx on ECS Fargate.
# Pulled from ECR Public (no Docker Hub rate limits on CI runners).
FROM public.ecr.aws/nginx/nginx:stable-alpine

# Short git SHA, passed in by CI - shown in the page badge so you can watch a rolling deploy happen.
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION}

# Hardened server config (security headers, no version banner, no-cache on the live task info).
COPY nginx/default.conf /etc/nginx/conf.d/default.conf

# Static site.
COPY site/ /usr/share/nginx/html/

# The official nginx entrypoint runs executable scripts in /docker-entrypoint.d/ before starting nginx.
# This one asks the ECS task metadata endpoint who we are and writes /task.json + /whoami.txt.
COPY task-info.sh /docker-entrypoint.d/40-task-info.sh
RUN chmod 0755 /docker-entrypoint.d/40-task-info.sh

EXPOSE 80
