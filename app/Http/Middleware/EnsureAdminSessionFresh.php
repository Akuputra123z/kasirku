<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Symfony\Component\HttpFoundation\Response;

class EnsureAdminSessionFresh
{
    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        if (! $user) {
            return $next($request);
        }

        $timeoutMinutes = max(5, (int) config('turnstile.admin_idle_timeout_minutes', 30));
        $lastActivity = $request->session()->get('admin_last_activity_at');
        $nowTs = now()->timestamp;

        if (is_int($lastActivity) && ($nowTs - $lastActivity) > ($timeoutMinutes * 60)) {
            activity('admin_security')
                ->causedBy($user)
                ->event('admin_session_timeout')
                ->withProperties([
                    'ip' => $request->header('CF-Connecting-IP') ?: $request->ip(),
                    'cf_country' => $request->header('CF-IPCountry'),
                ])
                ->log('Sesi admin otomatis berakhir karena tidak aktif selama '.$timeoutMinutes.' menit.');

            Auth::logout();
            $request->session()->invalidate();
            $request->session()->regenerateToken();

            return redirect()->route('admin.login')->withErrors([
                'email' => 'Sesi admin berakhir karena tidak aktif. Silakan masuk kembali.',
            ]);
        }

        $request->session()->put('admin_last_activity_at', $nowTs);

        return $next($request);
    }
}
