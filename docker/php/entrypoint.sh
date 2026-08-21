#!/usr/bin/env bash
set -euo pipefail

APP_DIR="${APP_DIR:-/var/www/html}"
IMAGE_APP="${IMAGE_APP:-/usr/src/app}"
READY_MARKER="${APP_DIR}/storage/logs/.charge-ready"

seed_app() {
  if [[ -f "${APP_DIR}/artisan" ]]; then
    return 0
  fi

  echo "[charge] Seeding application volume from image..."
  mkdir -p "${APP_DIR}"
  (
    flock -x 200
    if [[ ! -f "${APP_DIR}/artisan" ]]; then
      cp -a "${IMAGE_APP}/." "${APP_DIR}/"
    fi
  ) 200>/tmp/charge-seed.lock
}

wait_for_app_files() {
  for _ in $(seq 1 60); do
    if [[ -f "${APP_DIR}/artisan" ]]; then
      return 0
    fi
    sleep 1
  done
  echo "[charge] Application files not found on shared volume." >&2
  return 1
}

wait_for_db() {
  if [[ -z "${DB_HOST:-}" ]]; then
    return 0
  fi

  echo "[charge] Waiting for database ${DB_HOST}:${DB_PORT:-3306}..."
  export MYSQL_PWD="${DB_PASSWORD:-}"
  for _ in $(seq 1 60); do
    if mysqladmin ping \
      -h"${DB_HOST}" \
      -P"${DB_PORT:-3306}" \
      -u"${DB_USERNAME:-root}" \
      --silent 2>/dev/null; then
      echo "[charge] Database is ready."
      unset MYSQL_PWD
      return 0
    fi
    sleep 2
  done
  unset MYSQL_PWD

  echo "[charge] Database did not become ready in time." >&2
  return 1
}

wait_for_ready_marker() {
  for _ in $(seq 1 90); do
    if [[ -f "${READY_MARKER}" ]]; then
      return 0
    fi
    sleep 2
  done
  echo "[charge] Timed out waiting for app bootstrap." >&2
  return 1
}

ensure_key() {
  cd "${APP_DIR}"

  if [[ -z "${APP_KEY:-}" ]] || [[ "${#APP_KEY}" -lt 10 ]]; then
    echo "[charge] Generating APP_KEY..."
    KEY="$(php artisan key:generate --show --no-interaction)"
    export APP_KEY="${KEY}"
    if [[ -f .env ]]; then
      if grep -q '^APP_KEY=' .env; then
        sed -i "s#^APP_KEY=.*#APP_KEY=${KEY}#" .env
      else
        echo "APP_KEY=${KEY}" >> .env
      fi
    fi
  fi
}

prepare_storage() {
  cd "${APP_DIR}"
  mkdir -p storage/framework/{cache,sessions,views} storage/logs bootstrap/cache
  chown -R www-data:www-data storage bootstrap/cache || true
}

bootstrap_app() {
  cd "${APP_DIR}"
  prepare_storage
  ensure_key

  if [[ "${CHARGE_RUN_MIGRATIONS:-true}" == "true" ]]; then
    php artisan migrate --force --no-interaction
  fi

  php artisan storage:link --force --no-interaction 2>/dev/null || true
  php artisan config:clear --no-interaction 2>/dev/null || true
  php artisan route:clear --no-interaction 2>/dev/null || true
  php artisan view:clear --no-interaction 2>/dev/null || true

  touch "${READY_MARKER}"
  chown www-data:www-data "${READY_MARKER}" || true
}

seed_app

case "${1:-}" in
  php-fpm|php-fpm*)
    wait_for_db
    bootstrap_app
    exec "$@"
    ;;
  queue|worker)
    wait_for_app_files
    wait_for_db
    wait_for_ready_marker
    prepare_storage
    exec supervisord -c /etc/supervisor/conf.d/charge.conf
    ;;
  scheduler)
    wait_for_app_files
    wait_for_db
    wait_for_ready_marker
    prepare_storage
    exec bash -c 'while true; do php /var/www/html/artisan schedule:run --verbose --no-interaction; sleep 60; done'
    ;;
  *)
    exec "$@"
    ;;
esac
