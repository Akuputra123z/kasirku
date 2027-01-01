<?php

namespace App\Http\Controllers\Admin;

use App\Http\Controllers\Controller;
use App\Models\User;
use App\Services\TurnstileService;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;
use Inertia\Response;

class LoginController extends Controller
{
    public function __construct(
        private TurnstileService $turnstile,
    ) {}

    public function create(): Response
    {
        $loginPath = trim((string) config('admin.login_path', 'admin/login'), '/') ?: 'admin/login';

        return Inertia::render('admin/login', [
            'turnstileSiteKey' => $this->turnstile->siteKey(),
            'loginUrl' => '/'.$loginPath,
        ]);
    }

    public function store(Request $request): RedirectResponse
    {
        $request->validate([
            'email' => ['required', 'email', 'max:255'],
            'password' => ['required', 'string', 'max:255'],
            'cf_turnstile_response' => ['nullable', 'string', 'max:2048'],
        ]);

        $clientIp = (string) ($request->header('CF-Connecting-IP') ?: $request->ip());
        $cfCountry = $request->header('CF-IPCountry');
        $emailNormalized = Str::lower(trim((string) $request->input('email')));
        $throttleKey = 'admin-login:'.hash('sha256', $emailNormalized.'|'.$clientIp);

        if (RateLimiter::tooManyAttempts($throttleKey, 5)) {
            $seconds = RateLimiter::availableIn($throttleKey);
            $minutes = (int) ceil($seconds / 60);

            activity('admin_security')
                ->event('admin_login_locked')
                ->withProperties([
                    'email' => $emailNormalized,
                    'ip' => $clientIp,
                    'cf_country' => $cfCountry,
                    'retry_after_seconds' => $seconds,
                ])
                ->log('Login admin ditolak karena terlalu banyak percobaan gagal.');

            throw ValidationException::withMessages([
                'email' => "Terlalu banyak percobaan gagal. Coba lagi dalam {$minutes} menit.",
            ]);
        }

        if ($this->turnstile->isEnabled()) {
            $token = $request->input('cf_turnstile_response')
                ?: $request->input('cf-turnstile-response');

            if (! $this->turnstile->verify(is_string($token) ? $token : null, 'admin_login', $clientIp)) {
                RateLimiter::hit($throttleKey, 900);

                activity('admin_security')
                    ->event('admin_turnstile_failed')
                    ->withProperties([
                        'email' => $emailNormalized,
                        'ip' => $clientIp,
                        'cf_country' => $cfCountry,
                    ])
                    ->log('Verifikasi Cloudflare Turnstile gagal saat login admin.');

                throw ValidationException::withMessages([
                    'cf_turnstile_response' => 'Verifikasi keamanan Cloudflare gagal. Muat ulang dan coba lagi.',
                ]);
            }
        }

        $user = User::where('email', $emailNormalized)->first();

        // Pesan error seragam (anti-enumeration) untuk password salah maupun akun non-admin.
        if (! $user || ! Hash::check((string) $request->input('password'), $user->password) || ! $user->can('manage-tenants')) {
            RateLimiter::hit($throttleKey, 900);

            activity('admin_security')
                ->event('admin_login_failed')
                ->withProperties([
                    'email' => $emailNormalized,
                    'ip' => $clientIp,
                    'cf_country' => $cfCountry,
                    'user_agent' => Str::limit((string) $request->userAgent(), 180),
                ])
                ->log('Percobaan login panel admin gagal.');

            throw ValidationException::withMessages([
                'email' => 'Email atau password salah.',
            ]);
        }

        RateLimiter::clear($throttleKey);

        if ($user->hasEnabledTwoFactorAuthentication()) {
            $request->session()->put('login.id', $user->getKey());
            $request->session()->put('login.remember', false);
            $request->session()->put('admin_last_activity_at', now()->timestamp);

            activity('admin_security')
                ->causedBy($user)
                ->event('admin_login_2fa_challenge')
                ->withProperties([
                    'ip' => $clientIp,
                    'cf_country' => $cfCountry,
                ])
                ->log('Admin lolos kredensial awal, menunggu verifikasi 2FA.');

            return redirect('/two-factor-challenge');
        }

        // Remember Me sengaja dimatikan untuk sesi Super Admin demi keamanan.
        auth()->login($user, false);

        $request->session()->regenerate();
        $request->session()->put('admin_last_activity_at', now()->timestamp);

        activity('admin_security')
            ->causedBy($user)
            ->event('admin_login_success')
            ->withProperties([
                'ip' => $clientIp,
                'cf_country' => $cfCountry,
                'has_2fa' => false,
                'user_agent' => Str::limit((string) $request->userAgent(), 180),
            ])
            ->log('Admin berhasil masuk ke panel pusat.');

        return redirect()->intended('/admin/tenant-analytics');
    }
}
