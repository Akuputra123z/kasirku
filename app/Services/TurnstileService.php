<?php

namespace App\Services;

use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class TurnstileService
{
    public function isEnabled(): bool
    {
        return trim((string) config('turnstile.site_key', '')) !== ''
            && trim((string) config('turnstile.secret_key', '')) !== '';
    }

    public function siteKey(): ?string
    {
        return $this->isEnabled()
            ? trim((string) config('turnstile.site_key'))
            : null;
    }

    /**
     * Verifikasi token Cloudflare Turnstile secara server-side (fail-closed).
     * Memastikan success === true, action cocok, dan hostname berada dalam allowlist.
     */
    public function verify(?string $token, string $expectedAction, ?string $remoteIp = null): bool
    {
        if (! $this->isEnabled()) {
            return true;
        }

        if (! is_string($token) || $token === '' || strlen($token) > 2048) {
            return false;
        }

        $allowedHostnames = (array) config('turnstile.hostnames', []);
        if ($allowedHostnames === []) {
            Log::error('Turnstile: TURNSTILE_HOSTNAMES kosong — fail closed.');

            return false;
        }

        $payload = [
            'secret' => (string) config('turnstile.secret_key'),
            'response' => $token,
        ];

        if ($remoteIp !== null && $remoteIp !== '') {
            $payload['remoteip'] = $remoteIp;
        }

        try {
            $response = Http::asForm()
                ->timeout(10)
                ->post('https://challenges.cloudflare.com/turnstile/v0/siteverify', $payload);

            if (! $response->successful()) {
                Log::warning('Turnstile siteverify HTTP error', ['status' => $response->status()]);

                return false;
            }

            $result = $response->json();
            if (! is_array($result) || ($result['success'] ?? false) !== true) {
                Log::warning('Turnstile verification rejected', [
                    'error_codes' => $result['error-codes'] ?? [],
                ]);

                return false;
            }

            $returnedAction = (string) ($result['action'] ?? '');
            if ($expectedAction !== '' && $returnedAction !== '' && $returnedAction !== $expectedAction) {
                Log::warning('Turnstile action mismatch', [
                    'expected' => $expectedAction,
                    'actual' => $returnedAction,
                ]);

                return false;
            }

            $hostname = strtolower((string) ($result['hostname'] ?? ''));
            if ($hostname === '' || ! in_array($hostname, $allowedHostnames, true)) {
                Log::warning('Turnstile hostname mismatch', [
                    'hostname' => $hostname,
                    'allowed' => $allowedHostnames,
                ]);

                return false;
            }

            return true;
        } catch (Throwable $e) {
            Log::error('Turnstile siteverify exception — fail closed', [
                'error' => $e->getMessage(),
            ]);

            return false;
        }
    }
}
