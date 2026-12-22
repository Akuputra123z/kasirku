<?php

namespace App\Providers;

use App\Models\Brand;
use App\Models\Category;
use App\Models\Conversation;
use App\Models\Customer;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\ProductVariant;
use App\Models\Shift;
use App\Models\StockMovement;
use App\Models\StoreCustomer;
use App\Models\Tenant;
use App\Models\TenantUser;
use App\Models\Transaction;
use App\Models\Voucher;
use App\Policies\ConversationPolicy;
use App\Services\TenantSyncService;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Date;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\ServiceProvider;
use Illuminate\Validation\Rules\Password;
use Inertia\Inertia;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void
    {
        //
    }

    public function boot(): void
    {
        $this->configureDefaults();
        $this->configureErrorPages();
        $this->configureTenantSync();
    }

    protected function configureDefaults(): void
    {
        Gate::policy(Conversation::class, ConversationPolicy::class);

        if (app()->isProduction()) {
            URL::forceScheme('https');
        }

        Date::use(CarbonImmutable::class);

        DB::prohibitDestructiveCommands(
            app()->isProduction(),
        );

        Gate::before(function ($user, $ability) {
            return $user->hasRole('super-admin') ? true : null;
        });

        Password::defaults(fn (): Password => Password::min(8));
    }

    protected function configureErrorPages(): void
    {
        Inertia::handleExceptionsUsing(function ($response) {
            if (in_array($response->statusCode(), [403, 404, 500, 503])) {
                try {
                    return $response->render('errors/index', [
                        'status' => $response->statusCode(),
                    ])->withSharedData();
                } catch (\Throwable $e) {
                    return $response->render('errors/index', [
                        'status' => $response->statusCode(),
                    ]);
                }
            }
        });
    }

    protected function configureTenantSync(): void
    {
        $touch = static function (int|string|null $tenantId, string $channel): void {
            app(TenantSyncService::class)->touch($tenantId, $channel);
        };

        $watchTenantModel = static function (string $modelClass, string $channel) use ($touch): void {
            $modelClass::saved(static fn ($model) => $touch($model->tenant_id ?? null, $channel));
            $modelClass::deleted(static fn ($model) => $touch($model->tenant_id ?? null, $channel));
        };

        $watchTenantModel(Transaction::class, 'transactions');
        $watchTenantModel(Product::class, 'catalog');
        $watchTenantModel(Category::class, 'catalog');
        $watchTenantModel(Brand::class, 'catalog');
        $watchTenantModel(StockMovement::class, 'catalog');
        $watchTenantModel(Shift::class, 'shifts');
        $watchTenantModel(PaymentMethod::class, 'store');
        $watchTenantModel(StoreCustomer::class, 'store');
        $watchTenantModel(TenantUser::class, 'store');
        $watchTenantModel(Voucher::class, 'store');

        $touchCustomerTenants = static function (Customer $customer) use ($touch): void {
            $tenantIds = StoreCustomer::where('customer_id', $customer->id)
                ->pluck('tenant_id')
                ->all();
            if (empty($tenantIds) && function_exists('tenant_id') && tenant_id()) {
                $tenantIds = [tenant_id()];
            }
            foreach ($tenantIds as $tid) {
                $touch($tid, 'store');
            }
        };
        Customer::saved($touchCustomerTenants);
        Customer::deleted($touchCustomerTenants);

        ProductVariant::saved(static fn (ProductVariant $variant) => $touch($variant->product?->tenant_id, 'catalog'));
        ProductVariant::deleted(static fn (ProductVariant $variant) => $touch($variant->product?->tenant_id, 'catalog'));
        Tenant::saved(static fn (Tenant $tenant) => $touch($tenant->id, 'store'));
    }
}
