# Charge 1.x

Docker stack for [Electrik](https://electrik.dev) — nginx, PHP 8.3-FPM, MariaDB, Redis, Mailpit, MinIO, queue workers, and scheduler.

## Requirements

- Docker Engine 24+ with Compose v2
- Sibling lab packages when building with `INSTALL_MODE=local` (default):
  - `../electrik`
  - `../slate`
  - `../teamwork`

Electrik 5.x is not on Packagist yet, so local path packages are used for the image build.

## Quick start

```bash
cp .env.example .env
docker compose build
docker compose up -d
```

Then open:

| Service | URL |
|---------|-----|
| App | http://localhost |
| Mailpit | http://localhost:8025 |
| MinIO console | http://localhost:9001 |
| phpMyAdmin | `docker compose --profile tools up -d phpmyadmin` → http://localhost:8080 |

## Services

| Container | Role |
|-----------|------|
| `charge-web` | nginx → PHP-FPM |
| `charge-app` | Laravel + Electrik (php-fpm) |
| `charge-worker` | queue workers (supervisor) |
| `charge-scheduler` | `schedule:run` loop |
| `charge-database` | MariaDB 11 |
| `charge-queue` | Redis 7 |
| `charge-mail` | Mailpit |
| `charge-storage` | MinIO (S3) |

## Useful commands

```bash
docker compose logs -f app web
docker compose exec app php artisan about
docker compose exec app php artisan electrik:stripe:sync
docker compose down
docker compose down -v   # also wipe volumes
```

## Build modes

| Target | When |
|--------|------|
| `app-local` (default) | Lab: path-install sibling Electrik/Slate/Teamwork |
| `app-packagist` | After Electrik 5.x is published on Packagist |

```bash
# default local build
docker compose build

# packagist (when Electrik 5.x is published)
docker compose build --build-arg ELECTRIK_CONSTRAINT='^5.0@alpha' \
  app --no-cache
# then set target: app-packagist in compose, or:
docker buildx build -f docker/php/Dockerfile --target app-packagist -t charge-app:1.x .
```

## Version

See `VERSION` (`1.0.0-dev`).
