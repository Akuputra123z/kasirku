<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureTenantActive
{
    public function handle(Request $request, Closure $next): Response
    {
        if (app()->bound('current.tenant')) {
            $tenant = app('current.tenant');

            if ($tenant->subscription_status !== 'active') {
                if ($request->expectsJson()) {
                    return response()->json([
                        'message' => "Toko \"{$tenant->name}\" sedang tidak aktif.",
                    ], 403);
                }

                session()->flash('suspended_tenant', $tenant->name);

                return redirect()->route('suspended');
            }

            return $next($request);
        }

        if ($request->expectsJson()) {
            return response()->json([
                'message' => 'Akun ini tidak terhubung ke toko aktif.',
            ], 403);
        }

        if ($request->user() && $request->user()->can('manage-tenants')) {
            return redirect()->route('admin.tenants');
        }

        return redirect()->route('marketplace.customer.dashboard');
    }
}
