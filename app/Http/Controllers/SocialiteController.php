<?php

namespace App\Http\Controllers;

use App\Models\User;
use Illuminate\Http\RedirectResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Log;
use Laravel\Socialite\Facades\Socialite;

class SocialiteController extends Controller
{
    public function redirect(): RedirectResponse
    {
        return Socialite::driver('google')
            ->redirectUrl(route('auth.google.callback'))
            ->redirect();
    }

    public function registerRedirect(): RedirectResponse
    {
        session()->put('google_action', 'register');

        return Socialite::driver('google')
            ->redirectUrl(route('auth.google.callback'))
            ->redirect();
    }

    public function callback(Request $request): RedirectResponse
    {
        $isRegistration = session()->pull('google_action') === 'register';
        $fallbackRoute = $isRegistration ? '/register' : '/login';

        if ($request->filled('error') || ! $request->filled('code')) {
            return redirect($fallbackRoute)->withErrors([
                'email' => 'Login Google dibatalkan atau gagal. Silakan coba lagi.',
            ]);
        }

        try {
            $googleUser = Socialite::driver('google')
                ->redirectUrl(route('auth.google.callback'))
                ->stateless()
                ->user();
        } catch (\Throwable $e) {
            Log::warning('Google OAuth callback failed', [
                'message' => $e->getMessage(),
            ]);

            return redirect($fallbackRoute)->withErrors([
                'email' => 'Gagal menghubungkan akun Google. Silakan coba lagi.',
            ]);
        }

        $email = strtolower(trim((string) $googleUser->getEmail()));

        if ($email === '') {
            return redirect($fallbackRoute)->withErrors([
                'email' => 'Email dari akun Google tidak tersedia.',
            ]);
        }

        if ($isRegistration) {
            $existingUser = User::whereRaw('LOWER(email) = ?', [$email])->first();
            if ($existingUser) {
                if (! $existingUser->email_verified_at) {
                    $existingUser->forceFill(['email_verified_at' => now()])->save();
                }

                Auth::login($existingUser, remember: true);
                $request->session()->regenerate();

                return redirect()->intended(config('fortify.home', '/dashboard'));
            }

            session()->put('google_register', [
                'name' => $googleUser->getName(),
                'email' => $email,
                'avatar' => $googleUser->getAvatar(),
            ]);

            return redirect('/register');
        }

        $user = User::whereRaw('LOWER(email) = ?', [$email])->first();

        if (! $user) {
            return redirect('/register')->withErrors([
                'email' => 'Akun dengan email Google ini belum terdaftar. Silakan daftar terlebih dahulu.',
            ]);
        }

        if (! $user->email_verified_at) {
            $user->forceFill(['email_verified_at' => now()])->save();
        }

        Auth::login($user, remember: true);
        $request->session()->regenerate();

        return redirect()->intended(config('fortify.home', '/dashboard'));
    }
}
