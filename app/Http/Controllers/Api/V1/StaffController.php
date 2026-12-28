<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\TenantUser;
use App\Models\User;
use Database\Seeders\RoleAndPermissionSeeder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rule;
use Spatie\Permission\Models\Role;
use Spatie\Permission\PermissionRegistrar;

class StaffController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        $search = trim((string) $request->query('search', ''));
        $currentUserId = $request->user()->id;

        $memberships = TenantUser::where('tenant_id', $tenant->id)
            ->with('user:id,name,email')
            ->latest()
            ->get()
            ->filter(function (TenantUser $m) use ($search) {
                if (! $m->user) {
                    return false;
                }
                if ($search === '') {
                    return true;
                }

                $needle = mb_strtolower($search);

                return str_contains(mb_strtolower($m->user->name), $needle)
                    || str_contains(mb_strtolower($m->user->email), $needle)
                    || str_contains(mb_strtolower((string) $m->role), $needle);
            })
            ->map(fn (TenantUser $m) => $this->formatStaff($m, $currentUserId))
            ->values();

        $roles = Role::where('guard_name', 'web')
            ->where('tenant_id', $tenant->id)
            ->whereNotIn('name', ['super-admin', 'owner'])
            ->pluck('name')
            ->values()
            ->all();

        if (empty($roles)) {
            $roles = ['admin', 'cashier', 'staff'];
        }

        return response()->json([
            'staff' => $memberships,
            'roles' => $roles,
            'can_manage' => $this->isManager($request->user()->id, $tenant->id),
            'max_staff' => method_exists($tenant, 'maxStaff') ? $tenant->maxStaff() : null,
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        if (! $this->isManager($request->user()->id, $tenant->id)) {
            return response()->json([
                'message' => 'Hanya pemilik atau admin toko yang dapat menambah karyawan.',
            ], 403);
        }

        $validated = $request->validate([
            'name' => ['required', 'string', 'min:2', 'max:160'],
            'email' => ['required', 'email', 'max:255', Rule::unique('users', 'email')],
            'password' => ['required', 'string', 'min:8'],
            'role' => ['required', 'string', 'max:50', 'not_in:super-admin,owner'],
        ], [
            'name.required' => 'Nama karyawan wajib diisi.',
            'name.min' => 'Nama karyawan minimal 2 karakter.',
            'email.required' => 'Email login karyawan wajib diisi.',
            'email.email' => 'Format email tidak valid.',
            'email.unique' => 'Email sudah terdaftar di sistem. Gunakan email lain untuk karyawan ini.',
            'password.required' => 'Kata sandi wajib diisi.',
            'password.min' => 'Kata sandi minimal 8 karakter.',
        ]);

        if (method_exists($tenant, 'maxStaff') && method_exists($tenant, 'staffUsers')) {
            if ($tenant->staffUsers()->count() >= $tenant->maxStaff()) {
                return response()->json([
                    'message' => 'Batas jumlah karyawan ('.$tenant->maxStaff().') telah tercapai. Upgrade paket untuk menambah karyawan.',
                ], 422);
            }
        }

        $membership = DB::transaction(function () use ($validated, $tenant) {
            $user = User::create([
                'name' => trim($validated['name']),
                'email' => strtolower(trim($validated['email'])),
                'password' => Hash::make($validated['password']),
                'email_verified_at' => now(),
            ]);

            $membership = TenantUser::create([
                'user_id' => $user->id,
                'tenant_id' => $tenant->id,
                'role' => $validated['role'],
                'is_active' => true,
            ]);

            $this->assignTenantRole($user, $validated['role'], $tenant->id);

            return $membership;
        });

        $membership->load('user:id,name,email');

        return response()->json([
            'message' => 'Karyawan berhasil ditambahkan.',
            'staff' => $this->formatStaff($membership, $request->user()->id),
        ], 201);
    }

    public function update(Request $request, User $user): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        if (! $this->isManager($request->user()->id, $tenant->id)) {
            return response()->json([
                'message' => 'Hanya pemilik atau admin toko yang dapat mengubah data karyawan.',
            ], 403);
        }

        $membership = TenantUser::where('user_id', $user->id)
            ->where('tenant_id', $tenant->id)
            ->first();

        if (! $membership) {
            abort(404);
        }

        $validated = $request->validate([
            'name' => ['sometimes', 'required', 'string', 'min:2', 'max:160'],
            'email' => ['sometimes', 'required', 'email', 'max:255', Rule::unique('users', 'email')->ignore($user->id)],
            'password' => ['sometimes', 'nullable', 'string', 'min:8'],
            'role' => ['sometimes', 'required', 'string', 'max:50', 'not_in:super-admin'],
            'is_active' => ['sometimes', 'boolean'],
        ]);

        if (array_key_exists('is_active', $validated) && ! $validated['is_active'] && $user->id === $request->user()->id) {
            return response()->json([
                'message' => 'Anda tidak dapat menonaktifkan akun Anda sendiri.',
            ], 422);
        }

        $userUpdates = [];
        if (array_key_exists('name', $validated)) {
            $userUpdates['name'] = trim($validated['name']);
        }
        if (array_key_exists('email', $validated)) {
            $userUpdates['email'] = strtolower(trim($validated['email']));
        }
        if (! empty($validated['password'])) {
            $userUpdates['password'] = Hash::make($validated['password']);
        }
        if (! empty($userUpdates)) {
            $user->update($userUpdates);
        }

        $memberUpdates = [];
        if (array_key_exists('role', $validated)) {
            $memberUpdates['role'] = $validated['role'];
        }
        if (array_key_exists('is_active', $validated)) {
            $memberUpdates['is_active'] = (bool) $validated['is_active'];
        }
        if (! empty($memberUpdates)) {
            $membership->update($memberUpdates);
        }

        if (array_key_exists('role', $validated)) {
            $this->assignTenantRole($user, $validated['role'], $tenant->id);
        }

        // Revoke active API tokens if employee is deactivated.
        if (array_key_exists('is_active', $validated) && ! $validated['is_active']) {
            $user->tokens()->delete();
        }

        $membership->refresh()->load('user:id,name,email');

        return response()->json([
            'message' => 'Data karyawan berhasil diperbarui.',
            'staff' => $this->formatStaff($membership, $request->user()->id),
        ]);
    }

    public function destroy(Request $request, User $user): JsonResponse
    {
        $tenant = tenant();
        if (! $tenant) {
            return response()->json(['message' => 'Toko tidak ditemukan.'], 404);
        }

        if (! $this->isManager($request->user()->id, $tenant->id)) {
            return response()->json([
                'message' => 'Hanya pemilik atau admin toko yang dapat menghapus karyawan.',
            ], 403);
        }

        if ($user->id === $request->user()->id) {
            return response()->json([
                'message' => 'Anda tidak dapat menghapus akun Anda sendiri.',
            ], 422);
        }

        $membership = TenantUser::where('user_id', $user->id)
            ->where('tenant_id', $tenant->id)
            ->first();

        if (! $membership) {
            abort(404);
        }

        $membership->delete();
        $user->tokens()->delete();

        $remainingMemberships = TenantUser::where('user_id', $user->id)->exists();
        if (! $remainingMemberships) {
            $user->delete();
        }

        return response()->json([
            'message' => 'Karyawan berhasil dihapus dari toko.',
        ]);
    }

    private function isManager(int $userId, int $tenantId): bool
    {
        return TenantUser::where('user_id', $userId)
            ->where('tenant_id', $tenantId)
            ->whereIn('role', ['owner', 'admin'])
            ->exists();
    }

    private function assignTenantRole(User $user, string $roleName, int $tenantId): void
    {
        config()->set('permission.cache.key', 'spatie.permission.cache.'.$tenantId);

        $role = Role::where('guard_name', 'web')
            ->where('tenant_id', $tenantId)
            ->where('name', $roleName)
            ->first();

        if (! $role) {
            (new RoleAndPermissionSeeder)->run($tenantId);
            $role = Role::where('guard_name', 'web')
                ->where('tenant_id', $tenantId)
                ->where('name', $roleName)
                ->first();
        }

        if ($role) {
            $user->syncRoles([$role]);
            app(PermissionRegistrar::class)->forgetCachedPermissions();
        }
    }

    private function formatStaff(TenantUser $m, int $currentUserId): array
    {
        return [
            'id' => $m->user->id,
            'name' => $m->user->name,
            'email' => $m->user->email,
            'role' => $m->role ?? 'staff',
            'is_active' => (bool) ($m->is_active ?? true),
            'is_current_user' => (int) $m->user->id === $currentUserId,
        ];
    }
}
