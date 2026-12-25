<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\TenantUser;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;

class AccountSettingsController extends Controller
{
    public function updateProfile(Request $request): JsonResponse
    {
        $user = $request->user();

        $validated = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:120'],
            'email' => [
                'required',
                'email',
                'max:255',
                Rule::unique('users', 'email')->ignore($user->id),
            ],
        ]);

        $user->update([
            'name' => trim($validated['name']),
            'email' => strtolower(trim($validated['email'])),
        ]);

        $tenant = tenant();
        $tenantUser = TenantUser::where('user_id', $user->id)
            ->where('tenant_id', $tenant?->id)
            ->first();

        return response()->json([
            'message' => 'Profil berhasil diperbarui.',
            'user' => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'store_role' => $tenantUser?->role ?? 'staff',
            ],
        ]);
    }

    public function updatePassword(Request $request): JsonResponse
    {
        $user = $request->user();

        $validated = $request->validate([
            'current_password' => ['required', 'string'],
            'password' => ['required', 'string', 'min:8', 'confirmed'],
        ]);

        if (! Hash::check($validated['current_password'], $user->password)) {
            return response()->json([
                'message' => 'Kata sandi saat ini tidak sesuai.',
            ], 422);
        }

        $user->update([
            'password' => Hash::make($validated['password']),
        ]);

        // Revoke other active device tokens for security after password change.
        $currentTokenId = $user->currentAccessToken()?->id;
        $user->tokens()
            ->when($currentTokenId, fn ($q) => $q->where('id', '!=', $currentTokenId))
            ->delete();

        return response()->json([
            'message' => 'Kata sandi berhasil diperbarui.',
        ]);
    }

    public function deleteAccount(Request $request): JsonResponse
    {
        $user = $request->user();

        $validated = $request->validate([
            'confirmation' => ['required', 'string', Rule::in(['HAPUS'])],
            'reason' => ['nullable', 'string', 'max:500'],
        ]);

        Log::info('In-app account deletion executed', [
            'user_id' => $user->id,
            'email' => $user->email,
            'reason' => $validated['reason'] ?? null,
        ]);

        $user->tokens()->delete();
        TenantUser::where('user_id', $user->id)->delete();
        $user->delete();

        return response()->json([
            'message' => 'Akun Anda berhasil dihapus secara permanen.',
        ]);
    }

    public function updateStore(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $isManager = TenantUser::where('user_id', $request->user()->id)
            ->where('tenant_id', $tenant->id)
            ->whereIn('role', ['owner', 'admin'])
            ->exists();

        if (! $isManager) {
            return response()->json([
                'message' => 'Hanya pemilik atau admin toko yang dapat mengubah profil toko.',
            ], 403);
        }

        $validated = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:120'],
            'address' => ['sometimes', 'nullable', 'string', 'max:500'],
            'phone' => ['sometimes', 'nullable', 'string', 'max:30'],
            'receipt_footer' => ['sometimes', 'nullable', 'string', 'max:200'],
            'paper_size' => ['sometimes', 'integer', Rule::in([58, 80])],
            'logo' => ['sometimes', 'nullable', 'image', 'max:4096'],
            'remove_logo' => ['sometimes', 'boolean'],
        ]);

        $settings = is_array($tenant->settings) ? $tenant->settings : [];
        if (array_key_exists('receipt_footer', $validated)) {
            $settings['receipt_footer'] = trim((string) ($validated['receipt_footer'] ?? '')) ?: 'TERIMA KASIH';
        }
        if (array_key_exists('paper_size', $validated)) {
            $settings['printing'] = is_array($settings['printing'] ?? null) ? $settings['printing'] : [];
            $settings['printing']['paper_size'] = (int) $validated['paper_size'];
        }

        $logoPath = $tenant->logo;
        if ($request->hasFile('logo')) {
            if ($logoPath) {
                Storage::disk('public')->delete($logoPath);
            }
            $logoPath = $request->file('logo')->store('logos/'.$tenant->id, 'public');
        } elseif ($request->boolean('remove_logo')) {
            if ($logoPath) {
                Storage::disk('public')->delete($logoPath);
            }
            $logoPath = null;
        }

        $tenant->update([
            'name' => array_key_exists('name', $validated) ? trim($validated['name']) : $tenant->name,
            'address' => array_key_exists('address', $validated) ? trim((string) ($validated['address'] ?? '')) : $tenant->address,
            'phone' => array_key_exists('phone', $validated) ? trim((string) ($validated['phone'] ?? '')) : $tenant->phone,
            'logo' => $logoPath,
            'settings' => $settings,
        ]);

        $tenant->refresh();

        return response()->json([
            'message' => 'Pengaturan toko berhasil disimpan.',
            'store' => [
                'id' => $tenant->id,
                'slug' => $tenant->slug,
                'name' => $tenant->name,
                'address' => $tenant->address ?? '',
                'phone' => $tenant->phone ?? '',
                'logo_url' => $tenant->logo ? Storage::disk('public')->url($tenant->logo) : null,
                'receipt_footer' => $tenant->settings['receipt_footer'] ?? 'TERIMA KASIH',
                'paper_size' => (int) ($tenant->settings['printing']['paper_size'] ?? 58),
                'qris_configured' => ! empty($tenant->settings['qris_static_payload']),
                'qris_merchant_name' => $tenant->settings['qris_merchant_name'] ?? null,
                'qris_merchant_city' => $tenant->settings['qris_merchant_city'] ?? null,
            ],
        ]);
    }

    public function ownerPinStatus(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $canManage = TenantUser::where('user_id', $request->user()->id)
            ->where('tenant_id', $tenant->id)
            ->whereIn('role', ['owner', 'admin'])
            ->exists();

        return response()->json([
            'has_pin' => ! empty($tenant->settings['owner_pin_hash']),
            'can_manage' => $canManage,
        ]);
    }

    public function updateOwnerPin(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $isManager = TenantUser::where('user_id', $request->user()->id)
            ->where('tenant_id', $tenant->id)
            ->whereIn('role', ['owner', 'admin'])
            ->exists();

        if (! $isManager) {
            return response()->json([
                'message' => 'Hanya pemilik atau admin toko yang dapat mengatur PIN Keamanan.',
            ], 403);
        }

        $validated = $request->validate([
            'pin' => ['required', 'string', 'digits:6'],
            'current_pin' => ['nullable', 'string', 'digits:6'],
        ]);

        $settings = $tenant->settings ?? [];
        $existingHash = $settings['owner_pin_hash'] ?? null;

        if (is_string($existingHash) && $existingHash !== '') {
            if (empty($validated['current_pin']) || ! Hash::check($validated['current_pin'], $existingHash)) {
                return response()->json([
                    'message' => 'PIN saat ini tidak sesuai.',
                ], 422);
            }
        }

        $settings['owner_pin_hash'] = Hash::make($validated['pin']);
        $tenant->update(['settings' => $settings]);

        return response()->json([
            'message' => 'PIN Keamanan Owner berhasil disimpan.',
            'has_pin' => true,
        ]);
    }
}
