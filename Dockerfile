# Neutral-named always-on web service: core + edge + refresh.
FROM golang:1.27-alpine AS build-refresh
WORKDIR /src
COPY refresh/ ./
RUN CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags='-s -w' -o /refresh .

FROM alpine:3.20
RUN apk add --no-cache ca-certificates curl gzip tar \
 && curl -fsSL -o /tmp/core.gz https://github.com/MetaCubeX/mihomo/releases/download/v1.19.33/mihomo-linux-amd64-compatible-v1.19.33.gz \
 && gzip -dc /tmp/core.gz > /usr/local/bin/core \
 && curl -fsSL -o /tmp/edge.tar.gz https://github.com/caddyserver/caddy/releases/download/v2.11.9/caddy_2.11.9_linux_amd64.tar.gz \
 && tar -xzf /tmp/edge.tar.gz -C /usr/local/bin caddy \
 && mv /usr/local/bin/caddy /usr/local/bin/edge \
 && rm -f /tmp/core.gz /tmp/edge.tar.gz \
 && apk del curl gzip tar
COPY rootfs/ /
COPY --from=build-refresh /refresh /usr/local/bin/refresh
RUN chmod +x /usr/local/bin/start.sh /usr/local/bin/core /usr/local/bin/edge /usr/local/bin/refresh
ENV FIRST_REFRESH_DELAY=30 REFRESH_SECONDS=2700 MAX_PER_COUNTRY=3 PORT=7860
EXPOSE 7860
CMD ["/bin/sh", "/usr/local/bin/start.sh"]
