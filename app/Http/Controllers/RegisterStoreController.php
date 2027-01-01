<?php

namespace App\Http\Controllers;

use App\Concerns\PasswordValidationRules;
use App\Concerns\ProfileValidationRules;
use App\Models\PaymentMethod;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\User;
use App\Services\BillingService;
use App\Support\BusinessCategories;
use Database\Seeders\RoleAndPermissionSeeder;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Validator;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use Spatie\Permission\Models\Role;

class RegisterStoreController extends Controller
{
    use PasswordValidationRules, ProfileValidationRules;

    public function __invoke(Request $request)
    {
        try {
            $validated = Validator::make($request->all(), [
                ...$this->profileRules(),
                'store_name' => ['nullable', 'string', 'min:2', 'max:120'],
                'business_category' => ['nullable', 'string', Rule::in(BusinessCategories::keys())],
                'password' => $this->passwordRules(),
                'google_registered' => ['nullable', 'boolean'],
            ])->validate();

            $isGoogleRegistered = (bool) ($validated['google_registered'] ?? false);
            $businessCategory = BusinessCategories::normalize($validated['business_category'] ?? null);

            $user = null;
            $createdTenant = null;

            DB::transaction(function () use ($validated, $isGoogleRegistered, $businessCategory, &$user, &$createdTenant) {
                $ownerName = trim($validated['name']);
                $storeName = trim((string) ($validated['store_name'] ?? '')) ?: $ownerName;
                $slug = Str::slug($storeName) ?: 'toko';
                $original = $slug;
                $i = 1;
                while (Tenant::where('slug', $slug)->exists()) {
                    $slug = $original.'-'.$i++;
                }

                $tenant = Tenant::create([
                    'name' => $storeName,
                    'slug' => $slug,
                    'business_category' => $businessCategory,
                ]);
                $createdTenant = $tenant;

                $email = strtolower(trim($validated['email']));
                $existingUser = User::whereRaw('LOWER(email) = ?', [$email])->first();

                if ($existingUser) {
                    $user = $existingUser;
                    if ($isGoogleRegistered && ! $user->email_verified_at) {
                        $user->forceFill(['email_verified_at' => now()])->save();
                    }
                    TenantUser::create([
                        'user_id' => $user->id,
                        'tenant_id' => $tenant->id,
                        'role' => 'owner',
                    ]);
                } else {
                    $user = User::create([
                        'name' => $ownerName,
                        'email' => $email,
                        'password' => Hash::make($validated['password']),
                        'email_verified_at' => $isGoogleRegistered ? now() : null,
                    ]);

                    TenantUser::create([
                        'user_id' => $user->id,
                        'tenant_id' => $tenant->id,
                        'role' => 'owner',
                    ]);
                }

                (new RoleAndPermissionSeeder)->run($tenant->id);

                foreach ([
                    ['Cash', 'Cash'], ['QRIS', 'E-Wallet'], ['GoPay', 'E-Wallet'],
                    ['ShopeePay', 'E-Wallet'], ['BCA', 'Bank'], ['Mandiri', 'Bank'], ['BRI', 'Bank'],
                ] as [$name, $type]) {
                    PaymentMethod::create(['name' => $name, 'type' => $type, 'is_active' => true, 'tenant_id' => $tenant->id]);
                }

                // Pakai instance role milik tenant ini, bukan lookup nama global
                // (spatie teams nonaktif → lookup global bisa mengenai role tenant lain).
                $ownerRole = Role::where('guard_name', 'web')
                    ->where('tenant_id', $tenant->id)
                    ->where('name', 'admin')
                    ->first();

                if ($ownerRole) {
                    $user->assignRole($ownerRole);
                }

                BusinessCategories::seedDefaultCategories($tenant);

                app(BillingService::class)->applyTrial($tenant);

                if (! $existingUser && ! $isGoogleRegistered) {
                    DB::afterCommit(function () use ($user) {
                        try {
                            $user->sendEmailVerificationNotification();
                        } catch (\Throwable $e) {
                            Log::warning('Failed to send verification email after store registration', [
                                'user_id' => $user->id,
                                'message' => $e->getMessage(),
                            ]);
                        }
                    });
                }
            });

            Auth::guard('web')->login($user, remember: true);
            $request->session()->regenerate();

            if ($createdTenant) {
                session(['tenant_id' => $createdTenant->id]);
            }

            $request->session()->save();

            if ($isGoogleRegistered) {
                if ($request->expectsJson()) {
                    return response()->json([
                        'status' => 'success',
                        'message' => 'Toko berhasil dibuat! Selamat datang di Mejakas.',
                        'redirect' => '/dashboard',
                    ]);
                }

                return redirect('/dashboard');
            }

            $message = 'Kode verifikasi telah dikirim ke email kamu.';

            if ($request->expectsJson()) {
                return response()->json([
                    'status' => 'success',
                    'message' => $message,
                    'redirect' => '/email/verify',
                ]);
            }

            return redirect('/email/verify')->with('status', $message);
        } catch (ValidationException $e) {
            if ($request->expectsJson()) {
                return response()->json(['errors' => $e->errors()], 422);
            }

            return back()->withErrors($e->errors());
        } catch (\Throwable $e) {
            if ($request->expectsJson()) {
                return response()->json(['error' => 'Terjadi kesalahan: '.$e->getMessage()], 422);
            }

            return back()->withErrors(['form' => 'Terjadi kesalahan: '.$e->getMessage()]);
        }
    }
}
