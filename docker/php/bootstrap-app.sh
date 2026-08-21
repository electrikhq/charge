#!/usr/bin/env bash
set -euo pipefail

cd /tmp
rm -rf app-build
composer create-project "laravel/laravel:${LARAVEL_CONSTRAINT}" app-build --no-interaction --prefer-dist
cd app-build

composer require blade-ui-kit/blade-icons codeat3/blade-carbon-icons --no-interaction

composer config minimum-stability alpha
composer config prefer-stable true

if [[ "${INSTALL_MODE}" == "local" ]]; then
  composer config repositories.electrik '{"type":"path","url":"/packages/electrik","options":{"symlink":false}}'
  composer config repositories.slate '{"type":"path","url":"/packages/slate","options":{"symlink":false}}'
  composer config repositories.teamwork '{"type":"path","url":"/packages/teamwork","options":{"symlink":false}}'
  composer require electrik/electrik:@dev --no-interaction --with-all-dependencies
else
  composer require "electrik/electrik:${ELECTRIK_CONSTRAINT}" --no-interaction --with-all-dependencies
fi

php artisan electrik:install --force --no-interaction

cat > routes/web.php << 'EOF'
<?php

use Illuminate\Support\Facades\Route;

Route::view('/', 'electrik-home')->name('home');

Route::view('/dashboard', 'electrik-dashboard')
    ->middleware(['auth', 'verified'])
    ->name('dashboard');
EOF

mkdir -p resources/views

cat > resources/views/electrik-home.blade.php << 'EOF'
<x-electrik::layouts.guest>
    <x-slate::card>
        <x-slate::card-header>
            <x-slate::card-title>Electrik</x-slate::card-title>
            <x-slate::card-description>
                Running on Charge {{ config('app.name') }} — Electrik {{ config('electrik.version') }}.
            </x-slate::card-description>
        </x-slate::card-header>
        <x-slate::card-content class="space-y-4 text-sm text-muted-foreground">
            <div class="flex flex-wrap gap-2">
                <x-slate::button as="a" href="{{ route('login') }}">Sign in</x-slate::button>
                <x-slate::button as="a" variant="outline" href="{{ route('register') }}">Create account</x-slate::button>
            </div>
        </x-slate::card-content>
    </x-slate::card>
</x-electrik::layouts.guest>
EOF

cat > resources/views/electrik-dashboard.blade.php << 'EOF'
<x-electrik::layouts.app>
    <x-slot:title>Dashboard</x-slot:title>
    @include('electrik::dashboard')
</x-electrik::layouts.app>
EOF

npm ci --omit=optional || npm install
npm run build

rm -rf node_modules

# Move built app into the image workdir
rm -rf /var/www/html
mkdir -p /var/www/html
cp -a /tmp/app-build/. /var/www/html/
rm -rf /tmp/app-build

chown -R www-data:www-data /var/www/html/storage /var/www/html/bootstrap/cache
