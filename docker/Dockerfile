# Keep FLUTTER_VERSION in sync with .github/workflows/pr-checks.yml and release.yml.
# Cirrus Labs stopped publishing ghcr.io/cirruslabs/flutter images in May 2026,
# so we install the official Flutter SDK tag directly.
# The web bundle is architecture-independent, so the build stage always runs on the
# builder's native platform; only the final nginx stage is per target platform
# (avoids running Flutter under QEMU for linux/arm64).
FROM --platform=$BUILDPLATFORM debian:bookworm-slim AS build

ARG FLUTTER_VERSION=3.47.9

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    git \
    unzip \
    xz-utils \
  && rm -rf /var/lib/apt/lists/* \
  && git clone --depth 1 --branch "${FLUTTER_VERSION}" https://github.com/flutter/flutter.git /opt/flutter

ENV PATH="/opt/flutter/bin:${PATH}"

RUN flutter config --no-analytics --enable-web && flutter precache --web

WORKDIR /app

COPY pubspec.yaml pubspec.lock ./

RUN --mount=type=cache,target=/root/.pub-cache \
    flutter pub get

COPY . .

# Same cache mount as `pub get`: the cache is not part of the image layers, so
# without it this step would download every package again.
RUN --mount=type=cache,target=/root/.pub-cache \
    flutter build web --release

FROM nginxinc/nginx-unprivileged:alpine

COPY --from=build /app/build/web /usr/share/nginx/html
COPY docker/nginx.conf /etc/nginx/nginx.conf

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --retries=3 \
  CMD wget --spider http://localhost:8080 || exit 1

CMD ["nginx", "-g", "daemon off;"]
