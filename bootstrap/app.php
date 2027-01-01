<?php

use App\Http\Middleware\CheckPermission;
use App\Http\Middleware\EnsureAdminSessionFresh;
use App\Http\Middleware\EnsureCentralContext;
use App\Http\Middleware\EnsureMarketplaceContext;
use App\Http\Middleware\EnsureTenantActive;
use App\Http\Middleware\HandleAppearance;
use App\Http\Middleware\HandleInertiaRequests;
use App\Http\Middleware\IdentifyTenant;
use App\Http\Middleware\RemovePoweredByHeader;
use App\Http\Middleware\SetTenantFromUser;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Middleware\AddLinkHeadersForPreloadedAssets;
use Spatie\Permission\Middleware\RoleMiddleware;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: [__DIR__.'/../routes/web.php', __DIR__.'/../routes/tenant.php'],
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        channels: __DIR__.'/../routes/channels.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->trustProxies(at: '*');

        $middleware->encryptCookies(except: ['appearance', 'sidebar_state', 'tenant']);

        $middleware->validateCsrfTokens(except: [
            'webhook/midtrans',
            'webhook/digiflazz',
            'rajaongkir/*',
        ]);

        $middleware->append(RemovePoweredByHeader::class);

        $middleware->web(append: [
            IdentifyTenant::class,
            HandleAppearance::class,
            HandleInertiaRequests::class,
            AddLinkHeadersForPreloadedAssets::class,
        ]);

        $middleware->alias([
            'permission' => CheckPermission::class,
            'role' => RoleMiddleware::class,
            'tenant.from-user' => SetTenantFromUser::class,
            'central.context' => EnsureCentralContext::class,
            'marketplace.context' => EnsureMarketplaceContext::class,
            'tenant.active' => EnsureTenantActive::class,
            'admin.session-fresh' => EnsureAdminSessionFresh::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        //
    })->create();
