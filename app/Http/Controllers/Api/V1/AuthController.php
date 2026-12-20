<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\PaymentMethod;
use App\Models\Shift;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use App\Services\BillingService;
use Database\Seeders\RoleAndPermissionSeeder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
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

        $expectedClientId = trim((string) config('services.google.client_id', ''));
        if ($expectedClientId === '') {
            return response()->json([
                'message' => 'Login Google belum dikonfigurasi di server.',
            ], 503);
        }

        $email = '';
        $emailVerified = false;
        $aud = '';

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

        if ($aud !== $expectedClientId || $email === '' || ! $emailVerified) {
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
            'name' => ['nullable', 'string', 'min:2', 'max:120'],
            'email' => ['required', 'email', 'max:255', 'unique:users,email'],
            'password' => ['required', 'string', 'min:8'],
            'device_name' => ['nullable', 'string', 'max:100'],
        ]);

        $user = null;
        $tenant = null;

        DB::transaction(function () use ($validated, $billing, &$user, &$tenant) {
            $storeName = trim($validated['store_name']);
            $ownerName = trim((string) ($validated['name'] ?? '')) ?: $storeName;

            $slug = Str::slug($storeName) ?: 'toko';
            $original = $slug;
            $i = 1;
            while (Tenant::where('slug', $slug)->exists()) {
                $slug = $original.'-'.$i++;
            }

            $tenant = Tenant::create([
                'name' => $storeName,
                'slug' => $slug,
                'subscription_status' => 'active',
            ]);

            $user = User::create([
                'name' => $ownerName,
                'email' => strtolower(trim($validated['email'])),
                'password' => Hash::make($validated['password']),
                'email_verified_at' => now(),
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

            $billing->applyTrial($tenant);
        });

        $deviceName = $validated['device_name'] ?? 'kasirku-mobile';
        $token = $user->createToken($deviceName)->plainTextToken;

        return response()->json([
            'message' => 'Akun toko berhasil dibuat.',
            'token' => $token,
            'user' => $this->formatUser($user, 'owner'),
            'permissions' => $user->getAllPermissions()->pluck('name')->values(),
            'store' => $this->formatStore($tenant->fresh()),
        ], 201);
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
