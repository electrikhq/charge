# syntax=docker/dockerfile:1.7

FROM php:8.3-fpm-bookworm AS runtime

ARG NODE_MAJOR=22

RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        curl \
        git \
        unzip \
        zip \
        libzip-dev \
        libpng-dev \
        libjpeg62-turbo-dev \
        libfreetype6-dev \
        libicu-dev \
        libonig-dev \
        libxml2-dev \
        default-mysql-client \
        supervisor \
        ca-certificates \
        gnupg \
        util-linux \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j"$(nproc)" \
        bcmath \
        exif \
        gd \
        intl \
        mbstring \
        pcntl \
        pdo_mysql \
        zip \
    && pecl install redis \
    && docker-php-ext-enable redis \
    && curl -fsSL https://deb.nodesource.com/setup_${NODE_MAJOR}.x | bash - \
    && apt-get install -y --no-install-recommends nodejs \
    && curl -fsSL https://getcomposer.org/installer | php -- --install-dir=/usr/local/bin --filename=composer \
    && rm -rf /var/lib/apt/lists/*

COPY docker/php/php.ini /usr/local/etc/php/conf.d/99-charge.ini
COPY docker/php/www.conf /usr/local/etc/php-fpm.d/zz-charge.conf
COPY docker/php/supervisord.conf /etc/supervisor/conf.d/charge.conf
COPY docker/php/entrypoint.sh /usr/local/bin/charge-entrypoint
COPY docker/php/bootstrap-app.sh /usr/local/bin/charge-bootstrap-app
RUN chmod +x /usr/local/bin/charge-entrypoint /usr/local/bin/charge-bootstrap-app

WORKDIR /var/www/html

# Local lab build: path-install sibling Electrik / Slate / Teamwork packages.
FROM runtime AS app-local

ARG ELECTRIK_CONSTRAINT="^5.0@alpha"
ARG LARAVEL_CONSTRAINT="^12.0"

COPY --from=electrik / /packages/electrik
COPY --from=slate / /packages/slate
COPY --from=teamwork / /packages/teamwork

RUN rm -rf \
      /packages/*/.git \
      /packages/*/vendor \
      /packages/*/node_modules \
      /packages/*/.cursor \
    && INSTALL_MODE=local \
      ELECTRIK_CONSTRAINT="${ELECTRIK_CONSTRAINT}" \
      LARAVEL_CONSTRAINT="${LARAVEL_CONSTRAINT}" \
      charge-bootstrap-app \
    && rm -rf /packages

RUN mkdir -p /usr/src/app \
    && cp -a /var/www/html/. /usr/src/app/ \
    && chown -R www-data:www-data /usr/src/app/storage /usr/src/app/bootstrap/cache

VOLUME ["/var/www/html"]

ENTRYPOINT ["charge-entrypoint"]
CMD ["php-fpm", "-F"]

# Packagist build (use when Electrik 5.x is published):
#   docker compose build --build-arg ELECTRIK_CONSTRAINT='^5.0@alpha'
#   with target: app-packagist
FROM runtime AS app-packagist

ARG ELECTRIK_CONSTRAINT="^5.0@alpha"
ARG LARAVEL_CONSTRAINT="^12.0"

RUN INSTALL_MODE=packagist \
    ELECTRIK_CONSTRAINT="${ELECTRIK_CONSTRAINT}" \
    LARAVEL_CONSTRAINT="${LARAVEL_CONSTRAINT}" \
    charge-bootstrap-app

RUN mkdir -p /usr/src/app \
    && cp -a /var/www/html/. /usr/src/app/ \
    && chown -R www-data:www-data /usr/src/app/storage /usr/src/app/bootstrap/cache

VOLUME ["/var/www/html"]

ENTRYPOINT ["charge-entrypoint"]
CMD ["php-fpm", "-F"]
