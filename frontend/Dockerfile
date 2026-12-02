FROM debian:bookworm-slim AS build
ARG FLUTTER_REVISION=5fc346839b5d0eef006ed8404392afb4dfae428d
RUN apt-get update && apt-get install -y --no-install-recommends git curl unzip xz-utils ca-certificates libglu1-mesa && rm -rf /var/lib/apt/lists/*
RUN git init /opt/flutter && cd /opt/flutter && git remote add origin https://github.com/flutter/flutter.git && git fetch --depth 1 origin tag 3.47.6 && test "$(git rev-parse FETCH_HEAD)" = "$FLUTTER_REVISION" && git checkout -b stable FETCH_HEAD
ENV PATH="/opt/flutter/bin:${PATH}"
RUN flutter config --enable-web --no-analytics && flutter precache --web
WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get
COPY . .
ARG API_BASE_URL
RUN test -n "$API_BASE_URL" && flutter build web --release --no-web-resources-cdn --dart-define=API_BASE_URL="$API_BASE_URL"
FROM nginx:1.28-alpine
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/build/web /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK CMD wget -qO- http://127.0.0.1/healthz || exit 1
