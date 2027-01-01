<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\PaymentMethod;
use App\Models\Shift;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use App\Notifications\PasswordResetOtpNotification;
use App\Services\BillingService;
use App\Support\BusinessCategories;
use Database\Seeders\RoleAndPermissionSeeder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Spatie\Permission\Models\Role;

class AuthController extends Controller
{
    public function login(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'email' => ['required', 'email'],
            'password' => ['required', 'string'],
            'device_name' => ['nullable', 'string', 'max:100'],
        ]);

        $user = User::where('email', $validated['email'])->first();

        if (! $user || ! Hash::check($validated['password'], $user->password)) {
            return response()->json([
                'message' => 'Email atau password salah.',
            ], 422);
        }

        $tenantUser = TenantUser::where('user_id', $user->id)
            ->where('is_active', true)
            ->first();

        if (! $tenantUser) {
            return response()->json([
                'message' => 'Akun ini tidak terdaftar sebagai staf/pemilik toko aktif.',
            ], 403);
        }

        $tenant = Tenant::find($tenantUser->tenant_id);

        if (! $tenant || $tenant->subscription_status !== 'active') {
            return response()->json([
                'message' => 'Toko sedang tidak aktif atau disuspend.',
            ], 403);
        }

        app()->instance('current.tenant', $tenant);
        config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenant->id);

        $deviceName = $validated['device_name'] ?? 'mejakas-mobile';
        $token = $user->createToken($deviceName)->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $this->formatUser($user, $tenantUser->role),
            'permissions' => $user->getAllPermissions()->pluck('name')->values(),
            'store' => $this->formatStore($tenant),
        ]);
    }

    /**
     * Daftar OAuth Client ID Google yang sah (Web, iOS, & tambahan dari env).
     *
     * @return list<string>
     */
    private function allowedGoogleClientIds(): array
    {
        return array_values(array_unique(array_filter([
            trim((string) config('services.google.client_id', '')),
            trim((string) config('services.google.ios_client_id', '')),
            ...((array) config('services.google.allowed_client_ids', [])),
        ])));
    }

    public function googleConfig(): JsonResponse
    {
        $clientId = trim((string) config('services.google.client_id', ''));

        return response()->json([
            'enabled' => $clientId !== '',
            'client_id' => $clientId !== '' ? $clientId : null,
        ]);
    }

    public function googleLogin(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'id_token' => ['nullable', 'string', 'required_without:access_token'],
            'access_token' => ['nullable', 'string', 'required_without:id_token'],
            'device_name' => ['nullable', 'string', 'max:100'],
        ]);

        $allowedClientIds = $this->allowedGoogleClientIds();
        if ($allowedClientIds === []) {
            return response()->json([
                'message' => 'Login Google belum dikonfigurasi di server.',
            ], 503);
        }

        $email = '';
        $emailVerified = false;
        $aud = '';
        $azp = '';

        try {
            if (! empty($validated['id_token'])) {
                $tokenInfo = Http::timeout(10)->get('https://oauth2.googleapis.com/tokeninfo', [
                    'id_token' => $validated['id_token'],
                ]);

                if (! $tokenInfo->ok()) {
                    return response()->json([
                        'message' => 'Token Google tidak valid atau sudah kedaluwarsa.',
                    ], 401);
                }

                $payload = $tokenInfo->json();
                $aud = (string) ($payload['aud'] ?? '');
                $azp = (string) ($payload['azp'] ?? '');
                $email = strtolower(trim((string) ($payload['email'] ?? '')));
                $emailVerified = filter_var($payload['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);
            } else {
                $tokenInfo = Http::timeout(10)->get('https://oauth2.googleapis.com/tokeninfo', [
                    'access_token' => $validated['access_token'],
                ]);

                if (! $tokenInfo->ok()) {
                    return response()->json([
                        'message' => 'Access token Google tidak valid atau sudah kedaluwarsa.',
                    ], 401);
                }

                $info = $tokenInfo->json();
                $aud = (string) ($info['aud'] ?? $info['azp'] ?? '');
                $azp = (string) ($info['azp'] ?? '');
                $email = strtolower(trim((string) ($info['email'] ?? '')));
                $emailVerified = filter_var($info['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);

                if ($email === '') {
                    $userInfo = Http::timeout(10)
                        ->withToken($validated['access_token'])
                        ->get('https://www.googleapis.com/oauth2/v3/userinfo');

                    if ($userInfo->ok()) {
                        $u = $userInfo->json();
                        $email = strtolower(trim((string) ($u['email'] ?? '')));
                        $emailVerified = filter_var($u['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);
                    }
                }
            }
        } catch (\Throwable) {
            return response()->json([
                'message' => 'Gagal memverifikasi token Google. Coba lagi.',
            ], 502);
        }

        $clientMatches = in_array($aud, $allowedClientIds, true)
            || ($azp !== '' && in_array($azp, $allowedClientIds, true));

        if (! $clientMatches || $email === '' || ! $emailVerified) {
            return response()->json([
                'message' => 'Verifikasi akun Google gagal. Pastikan Client ID sudah sesuai.',
            ], 401);
        }

        $user = User::whereRaw('LOWER(email) = ?', [$email])->first();

        if (! $user) {
            return response()->json([
                'message' => 'Email Google ini belum terdaftar. Silakan daftar toko terlebih dahulu.',
            ], 404);
        }

        $tenantUser = TenantUser::where('user_id', $user->id)
            ->where('is_active', true)
            ->first();

        if (! $tenantUser) {
            return response()->json([
                'message' => 'Akun ini tidak terdaftar sebagai staf/pemilik toko aktif.',
            ], 403);
        }

        $tenant = Tenant::find($tenantUser->tenant_id);

        if (! $tenant || $tenant->subscription_status !== 'active') {
            return response()->json([
                'message' => 'Toko sedang tidak aktif atau disuspend.',
            ], 403);
        }

        app()->instance('current.tenant', $tenant);
        config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenant->id);

        $deviceName = $validated['device_name'] ?? 'mejakas-google-mobile';
        $token = $user->createToken($deviceName)->plainTextToken;

        return response()->json([
            'token' => $token,
            'user' => $this->formatUser($user, $tenantUser->role),
            'permissions' => $user->getAllPermissions()->pluck('name')->values(),
            'store' => $this->formatStore($tenant),
        ]);
    }

    public function register(Request $request, BillingService $billing): JsonResponse
    {
        $validated = $request->validate([
            'store_name' => ['required', 'string', 'min:2', 'max:120'],
            'business_category' => ['nullable', 'string', Rule::in(BusinessCategories::keys())],
            'name' => ['nullable', 'string', 'min:2', 'max:120'],
            'email' => ['required', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'string', 'min:8'],
            'device_name' => ['nullable', 'string', 'max:100'],
        ]);

        $email = strtolower(trim($validated['email']));
        [$user] = $this->provisionStoreAccount(
            storeName: trim($validated['store_name']),
            businessCategory: BusinessCategories::normalize($validated['business_category'] ?? null),
            ownerName: trim((string) ($validated['name'] ?? '')) ?: trim($validated['store_name']),
            email: $email,
            password: $validated['password'],
            verified: false,
            billing: $billing,
        );

        try {
            $user->sendEmailVerificationNotification();
        } catch (\Throwable $e) {
            Log::warning('Failed to send mobile registration OTP email', [
                'user_id' => $user->id,
                'message' => $e->getMessage(),
            ]);
        }

        return response()->json([
            'message' => 'Kode OTP 6 digit telah dikirim ke email Anda. Silakan verifikasi untuk masuk.',
            'requires_verification' => true,
            'email' => $user->email,
        ], 201);
    }

    public function verifyOtp(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'email' => ['required', 'email'],
            'code' => ['required', 'string', 'size:6'],
            'device_name' => ['nullable', 'string', 'max:100'],
        ]);

        $email = strtolower(trim($validated['email']));
        $attemptKey = 'mobile-otp-verify:'.$email;

        if (RateLimiter::tooManyAttempts($attemptKey, 5)) {
            $seconds = RateLimiter::availableIn($attemptKey);

            return response()->json([
                'message' => "Terlalu banyak percobaan kode OTP salah. Coba lagi dalam {$seconds} detik.",
            ], 429);
        }

        $user = User::whereRaw('LOWER(email) = ?', [$email])->first();

        if (! $user) {
            RateLimiter::hit($attemptKey, 600);

            return response()->json([
                'message' => 'Kode OTP tidak valid atau sudah kedaluwarsa.',
            ], 422);
        }

        if (
            ! $user->email_verification_code ||
            ! hash_equals((string) $user->email_verification_code, trim($validated['code'])) ||
            ! $user->email_verification_code_expires_at ||
            $user->email_verification_code_expires_at->isPast()
        ) {
            RateLimiter::hit($attemptKey, 600);

            return response()->json([
                'message' => 'Kode OTP tidak valid atau sudah kedaluwarsa. Silakan minta kode baru.',
            ], 422);
        }

        RateLimiter::clear($attemptKey);

        $user->forceFill([
            'email_verified_at' => now(),
            'email_verification_code' => null,
            'email_verification_code_expires_at' => null,
        ])->save();

        $tenantUser = TenantUser::where('user_id', $user->id)
            ->where('is_active', true)
            ->first();

        $tenant = $tenantUser ? Tenant::find($tenantUser->tenant_id) : null;

        if (! $tenantUser || ! $tenant || $tenant->subscription_status !== 'active') {
            return response()->json([
                'message' => 'Email terverifikasi, namun akun belum terhubung ke toko aktif.',
            ], 403);
        }

        app()->instance('current.tenant', $tenant);
        config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenant->id);

        $deviceName = $validated['device_name'] ?? 'mejakas-mobile';
        $token = $user->createToken($deviceName)->plainTextToken;

        return response()->json([
            'message' => 'Verifikasi berhasil! Selamat datang di Mejakas.',
            'token' => $token,
            'user' => $this->formatUser($user, $tenantUser->role),
            'permissions' => $user->getAllPermissions()->pluck('name')->values(),
            'store' => $this->formatStore($tenant),
        ]);
    }

    public function resendOtp(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'email' => ['required', 'email'],
        ]);

        $email = strtolower(trim($validated['email']));
        $cooldownKey = 'mobile-otp-resend:'.$email;

        if (RateLimiter::tooManyAttempts($cooldownKey, 1)) {
            $seconds = RateLimiter::availableIn($cooldownKey);

            return response()->json([
                'message' => "Tunggu {$seconds} detik sebelum mengirim ulang kode OTP.",
            ], 429);
        }

        RateLimiter::hit($cooldownKey, 60);

        $user = User::whereRaw('LOWER(email) = ?', [$email])->first();
        if ($user && ! $user->hasVerifiedEmail()) {
            try {
                $user->sendEmailVerificationNotification();
            } catch (\Throwable $e) {
                Log::warning('Failed to resend mobile OTP email', [
                    'user_id' => $user->id,
                    'message' => $e->getMessage(),
                ]);

                return response()->json([
                    'message' => 'Gagal mengirim email OTP. Silakan coba lagi sebentar.',
                ], 502);
            }
        }

        return response()->json([
            'message' => 'Kode OTP baru telah dikirim ke email Anda.',
        ]);
    }

    public function forgotPassword(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'email' => ['required', 'email'],
        ]);

        $email = strtolower(trim($validated['email']));
        $cooldownKey = 'mobile-pwd-reset-send:'.$email;

        if (RateLimiter::tooManyAttempts($cooldownKey, 1)) {
            $seconds = RateLimiter::availableIn($cooldownKey);

            return response()->json([
                'message' => "Tunggu {$seconds} detik sebelum meminta kode OTP baru.",
            ], 429);
        }

        RateLimiter::hit($cooldownKey, 60);

        $user = User::whereRaw('LOWER(email) = ?', [$email])->first();

        if ($user) {
            $code = str_pad((string) random_int(0, 999999), 6, '0', STR_PAD_LEFT);
            Cache::put(
                'mobile_pwd_reset:'.$email,
                [
                    'code_hash' => Hash::make($code),
                    'user_id' => $user->id,
                ],
                now()->addMinutes(10),
            );

            try {
                $user->notify(new PasswordResetOtpNotification($code));
            } catch (\Throwable $e) {
                Log::warning('Failed to send mobile password reset OTP email', [
                    'user_id' => $user->id,
                    'message' => $e->getMessage(),
                ]);

                return response()->json([
                    'message' => 'Gagal mengirim email OTP. Silakan coba lagi sebentar.',
                ], 502);
            }
        }

        return response()->json([
            'message' => 'Jika email terdaftar, kode OTP 6 digit telah dikirim ke email Anda.',
        ]);
    }

    public function resetPassword(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'email' => ['required', 'email'],
            'code' => ['required', 'string', 'size:6'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);

        $email = strtolower(trim($validated['email']));
        $attemptKey = 'mobile-pwd-reset-verify:'.$email;

        if (RateLimiter::tooManyAttempts($attemptKey, 5)) {
            $seconds = RateLimiter::availableIn($attemptKey);

            return response()->json([
                'message' => "Terlalu banyak percobaan kode OTP salah. Coba lagi dalam {$seconds} detik.",
            ], 429);
        }

        $cached = Cache::get('mobile_pwd_reset:'.$email);

        if (
            ! is_array($cached) ||
            empty($cached['code_hash']) ||
            ! Hash::check(trim($validated['code']), (string) $cached['code_hash'])
        ) {
            RateLimiter::hit($attemptKey, 600);

            return response()->json([
                'message' => 'Kode OTP tidak valid atau sudah kedaluwarsa.',
            ], 422);
        }

        $user = User::find($cached['user_id'] ?? null);
        if (! $user) {
            return response()->json([
                'message' => 'Akun tidak ditemukan.',
            ], 404);
        }

        $user->forceFill([
            'password' => Hash::make($validated['password']),
            'email_verified_at' => $user->email_verified_at ?? now(),
        ])->save();

        // Revoke existing API tokens for security after password reset.
        $user->tokens()->delete();

        Cache::forget('mobile_pwd_reset:'.$email);
        RateLimiter::clear($attemptKey);

        return response()->json([
            'message' => 'Kata sandi berhasil direset. Silakan masuk dengan kata sandi baru Anda.',
        ]);
    }

    public function googleRegister(Request $request, BillingService $billing): JsonResponse
    {
        $validated = $request->validate([
            'store_name' => ['required', 'string', 'min:2', 'max:120'],
            'business_category' => ['nullable', 'string', Rule::in(BusinessCategories::keys())],
            'id_token' => ['nullable', 'string', 'required_without:access_token'],
            'access_token' => ['nullable', 'string', 'required_without:id_token'],
            'device_name' => ['nullable', 'string', 'max:100'],
        ]);

        $allowedClientIds = $this->allowedGoogleClientIds();
        if ($allowedClientIds === []) {
            return response()->json([
                'message' => 'Login Google belum dikonfigurasi di server.',
            ], 503);
        }

        $email = '';
        $name = '';
        $emailVerified = false;
        $aud = '';
        $azp = '';

        try {
            if (! empty($validated['id_token'])) {
                $tokenInfo = Http::timeout(10)->get('https://oauth2.googleapis.com/tokeninfo', [
                    'id_token' => $validated['id_token'],
                ]);

                if (! $tokenInfo->ok()) {
                    return response()->json(['message' => 'Token Google tidak valid.'], 401);
                }

                $payload = $tokenInfo->json();
                $aud = (string) ($payload['aud'] ?? '');
                $azp = (string) ($payload['azp'] ?? '');
                $email = strtolower(trim((string) ($payload['email'] ?? '')));
                $name = trim((string) ($payload['name'] ?? ''));
                $emailVerified = filter_var($payload['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);
            } else {
                $tokenInfo = Http::timeout(10)->get('https://oauth2.googleapis.com/tokeninfo', [
                    'access_token' => $validated['access_token'],
                ]);

                if (! $tokenInfo->ok()) {
                    return response()->json(['message' => 'Access token Google tidak valid.'], 401);
                }

                $info = $tokenInfo->json();
                $aud = (string) ($info['aud'] ?? $info['azp'] ?? '');
                $azp = (string) ($info['azp'] ?? '');
                $email = strtolower(trim((string) ($info['email'] ?? '')));
                $emailVerified = filter_var($info['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);

                $userInfo = Http::timeout(10)
                    ->withToken($validated['access_token'])
                    ->get('https://www.googleapis.com/oauth2/v3/userinfo');

                if ($userInfo->ok()) {
                    $u = $userInfo->json();
                    $email = $email ?: strtolower(trim((string) ($u['email'] ?? '')));
                    $name = trim((string) ($u['name'] ?? ''));
                    $emailVerified = $emailVerified || filter_var($u['email_verified'] ?? false, FILTER_VALIDATE_BOOLEAN);
                }
            }
        } catch (\Throwable) {
            return response()->json(['message' => 'Gagal memverifikasi akun Google.'], 502);
        }

        $clientMatches = in_array($aud, $allowedClientIds, true)
            || ($azp !== '' && in_array($azp, $allowedClientIds, true));

        if (! $clientMatches || $email === '' || ! $emailVerified) {
            return response()->json(['message' => 'Verifikasi akun Google gagal.'], 401);
        }

        $existingUser = User::whereRaw('LOWER(email) = ?', [$email])->first();
        if ($existingUser) {
            $tenantUser = TenantUser::where('user_id', $existingUser->id)->where('is_active', true)->first();
            $tenant = $tenantUser ? Tenant::find($tenantUser->tenant_id) : null;

            if ($tenantUser && $tenant && $tenant->subscription_status === 'active') {
                if (! $existingUser->email_verified_at) {
                    $existingUser->forceFill(['email_verified_at' => now()])->save();
                }

                app()->instance('current.tenant', $tenant);
                config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenant->id);
                $token = $existingUser->createToken($validated['device_name'] ?? 'mejakas-google-mobile')->plainTextToken;

                return response()->json([
                    'message' => 'Akun Google sudah terdaftar. Berhasil masuk!',
                    'token' => $token,
                    'user' => $this->formatUser($existingUser, $tenantUser->role),
                    'permissions' => $existingUser->getAllPermissions()->pluck('name')->values(),
                    'store' => $this->formatStore($tenant),
                ]);
            }

            return response()->json([
                'message' => 'Email Google ini sudah terdaftar namun tidak memiliki toko aktif.',
            ], 422);
        }

        $storeName = trim($validated['store_name']);
        [$user, $tenant] = $this->provisionStoreAccount(
            storeName: $storeName,
            businessCategory: BusinessCategories::normalize($validated['business_category'] ?? null),
            ownerName: $name !== '' ? $name : $storeName,
            email: $email,
            password: Str::password(32),
            verified: true,
            billing: $billing,
        );

        $token = $user->createToken($validated['device_name'] ?? 'mejakas-google-mobile')->plainTextToken;

        return response()->json([
            'message' => 'Akun toko berhasil dibuat dengan Google.',
            'token' => $token,
            'user' => $this->formatUser($user, 'owner'),
            'permissions' => $user->getAllPermissions()->pluck('name')->values(),
            'store' => $this->formatStore($tenant->fresh()),
        ], 201);
    }

    /**
     * @return array{0: User, 1: Tenant}
     */
    protected function provisionStoreAccount(
        string $storeName,
        string $businessCategory,
        string $ownerName,
        string $email,
        string $password,
        bool $verified,
        BillingService $billing,
    ): array {
        $user = null;
        $tenant = null;

        DB::transaction(function () use ($storeName, $businessCategory, $ownerName, $email, $password, $verified, $billing, &$user, &$tenant) {
            $slug = Str::slug($storeName) ?: 'toko';
            $original = $slug;
            $i = 1;
            while (Tenant::where('slug', $slug)->exists()) {
                $slug = $original.'-'.$i++;
            }

            $tenant = Tenant::create([
                'name' => $storeName,
                'slug' => $slug,
                'business_category' => BusinessCategories::normalize($businessCategory),
                'subscription_status' => 'active',
            ]);

            $user = User::create([
                'name' => $ownerName,
                'email' => $email,
                'password' => Hash::make($password),
                'email_verified_at' => $verified ? now() : null,
            ]);

            TenantUser::create([
                'user_id' => $user->id,
                'tenant_id' => $tenant->id,
                'role' => 'owner',
                'is_active' => true,
            ]);

            app()->instance('current.tenant', $tenant);
            config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenant->id);

            (new RoleAndPermissionSeeder)->run($tenant->id);

            foreach ([
                ['Tunai', 'cash'],
                ['QRIS', 'qris'],
                ['Transfer BCA', 'transfer'],
                ['Transfer Mandiri', 'transfer'],
            ] as [$name, $type]) {
                PaymentMethod::create([
                    'name' => $name,
                    'type' => $type,
                    'is_active' => true,
                    'tenant_id' => $tenant->id,
                ]);
            }

            $ownerRole = Role::where('guard_name', 'web')
                ->where('tenant_id', $tenant->id)
                ->where('name', 'admin')
                ->first();

            if ($ownerRole) {
                $user->assignRole($ownerRole);
            }

            BusinessCategories::seedDefaultCategories($tenant);

            $billing->applyTrial($tenant);
        });

        return [$user, $tenant];
    }

    public function me(Request $request): JsonResponse
    {
        $user = $request->user();
        $tenant = tenant();
        $tenantUser = TenantUser::where('user_id', $user->id)
            ->where('tenant_id', $tenant?->id)
            ->first();

        $activeShift = Shift::where('user_id', $user->id)
            ->whereNull('end_time')
            ->first();

        return response()->json([
            'user' => $this->formatUser($user, $tenantUser?->role ?? 'staff'),
            'permissions' => $user->getAllPermissions()->pluck('name')->values(),
            'store' => $tenant ? $this->formatStore($tenant) : null,
            'active_shift' => $activeShift ? [
                'id' => $activeShift->id,
                'start_time' => $activeShift->start_time?->toIso8601String(),
                'starting_cash' => (float) $activeShift->starting_cash,
            ] : null,
        ]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()?->currentAccessToken()?->delete();

        return response()->json([
            'message' => 'Berhasil keluar.',
        ]);
    }

    /**
     * @return array<string, mixed>
     */
    private function formatUser(User $user, string $storeRole): array
    {
        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'store_role' => $storeRole,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    private function formatStore(Tenant $tenant): array
    {
        return [
            'id' => $tenant->id,
            'slug' => $tenant->slug,
            'name' => $tenant->name,
            'business_category' => BusinessCategories::normalize($tenant->business_category),
            'address' => $tenant->address ?? '',
            'phone' => $tenant->phone ?? '',
            'city' => $tenant->city ?? '',
            'logo_url' => $tenant->logo ? Storage::disk('public')->url($tenant->logo) : null,
            'receipt_footer' => $tenant->settings['receipt_footer'] ?? 'TERIMA KASIH',
            'paper_size' => (int) ($tenant->settings['printing']['paper_size'] ?? 58),
            'qris_configured' => ! empty($tenant->settings['qris_static_payload']),
            'qris_merchant_name' => $tenant->settings['qris_merchant_name'] ?? null,
            'qris_merchant_city' => $tenant->settings['qris_merchant_city'] ?? null,
        ];
    }
}
