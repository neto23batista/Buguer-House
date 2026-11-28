FROM dunglas/frankenphp:1-php8.4-alpine@sha256:f81693fa548684eb12964eeab78d86325b75c5cd91289c09ffc4dd4404a641e5 AS runtime

WORKDIR /app
RUN apk add --no-cache 'libxml2>=2.13.9-r5' \
    && install-php-extensions gd pdo_mysql \
    && cp "$PHP_INI_DIR/php.ini-production" "$PHP_INI_DIR/php.ini" \
    && setcap -r /usr/local/bin/frankenphp \
    && chown -R www-data:www-data /data/caddy /config/caddy
COPY docker/php-production.ini /usr/local/etc/php/conf.d/burger-house.ini
COPY Caddyfile /etc/caddy/Caddyfile
COPY app ./app
COPY public ./public
COPY database ./database
COPY bin ./bin

ENV PORT=8080 APP_ENV=production SESSION_DRIVER=mysql SESSION_COOKIE_SECURE=1
USER www-data:www-data
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=8s --start-period=15s --retries=3 \
    CMD php -r 'exit(@file_get_contents("http://127.0.0.1:" . (getenv("PORT") ?: "8080") . "/health.php") === false ? 1 : 0);'
CMD ["frankenphp", "run", "--config", "/etc/caddy/Caddyfile"]

FROM aquasec/trivy:0.76.2@sha256:8f6bb947dbc528902e11f2f5be52f7b519f6a39d5d148f41166f2040499768fb AS security-scan
ENV TRIVY_DISABLE_TELEMETRY=true
RUN --mount=from=runtime,target=/image,ro \
    trivy rootfs --scanners vuln --no-progress --format sarif --output /runtime-security.sarif /image

FROM scratch AS security-report
COPY --from=security-scan /runtime-security.sarif /

FROM security-scan AS security-gate
# Check the same filesystem with the advisory database used for the report.
RUN --mount=from=runtime,target=/image,ro \
    trivy rootfs --scanners vuln --skip-db-update --no-progress --severity HIGH,CRITICAL \
        --ignore-unfixed --exit-code 1 /image

FROM runtime AS production
COPY --from=security-gate /runtime-security.sarif /usr/local/share/burger-house/runtime-security.sarif
