# syntax=docker/dockerfile:1

ARG FRP_VERSION=v0.73.0

FROM --platform=$BUILDPLATFORM alpine:latest AS source
ARG FRP_VERSION
RUN apk upgrade --no-cache && apk add --no-cache curl tar \
 && mkdir -p /src \
 && curl -fsSL "https://github.com/fatedier/frp/archive/refs/tags/${FRP_VERSION}.tar.gz" \
    | tar -xz --strip-components=1 -C /src \
 && addgroup -S frp \
 && adduser -S -G frp -h /nonexistent -s /sbin/nologin frp \
 && install -d -o frp -g frp /rootfs/tmp/frp /rootfs/tmp/cert /rootfs/tmp/log/frp

FROM --platform=$BUILDPLATFORM node:alpine AS web
ARG SERVICE=frps
WORKDIR /web
COPY --from=source /src/web/ ./
RUN --mount=type=cache,target=/root/.npm \
    npm ci --ignore-scripts \
 && npm run build-only --workspace "${SERVICE}"

FROM --platform=$BUILDPLATFORM golang:alpine AS build
ARG SERVICE=frps
ARG TARGETOS TARGETARCH
ARG OPTIMIZATION=standard
ENV CGO_ENABLED=0 GOTOOLCHAIN=local
RUN apk upgrade --no-cache && apk add --no-cache tzdata
WORKDIR /src
COPY --from=source /src/ ./
COPY --from=web /web/${SERVICE}/dist ./web/${SERVICE}/dist
RUN --mount=type=cache,target=/root/.cache/go-build \
    --mount=type=cache,target=/go/pkg/mod \
    set -eux; \
    export GOOS="${TARGETOS:-linux}" GOARCH="${TARGETARCH:-$(go env GOARCH)}"; \
    if [ "${OPTIMIZATION}" = "modern" ]; then \
      case "${GOARCH}" in \
        amd64) export GOAMD64=v3 ;; \
        arm64) export GOARM64=v8.2 ;; \
      esac; \
    fi; \
    go build -trimpath -tags "${SERVICE}" -ldflags "-s -w" -o /out/frp "./cmd/${SERVICE}"

FROM scratch AS runtime-base
COPY --from=source /etc/passwd /etc/group /etc/
COPY --from=source /rootfs/tmp/ /tmp/
COPY --from=build /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
COPY --from=build /usr/share/zoneinfo/ /usr/share/zoneinfo/
ENV PATH=/usr/local/bin SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
USER frp
WORKDIR /tmp/frp

FROM runtime-base AS frps
COPY --from=build /out/frp /usr/local/bin/frps
EXPOSE 7000 7500
ENTRYPOINT ["frps"]
CMD ["-c", "/tmp/frp/frps.toml"]

FROM runtime-base AS frpc
COPY --from=build /out/frp /usr/local/bin/frpc
EXPOSE 7000 7400
ENTRYPOINT ["frpc"]
CMD ["-c", "/tmp/frp/frpc.toml"]
