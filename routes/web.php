<?php

use App\Http\Controllers\Admin\AdminDashboardController;
use App\Http\Controllers\Admin\AuditLogController;
use App\Http\Controllers\Admin\BannerController;
use App\Http\Controllers\Admin\FlashSaleController;
use App\Http\Controllers\Admin\LoginController;
use App\Http\Controllers\Admin\MarketplaceCategoryController;
use App\Http\Controllers\Admin\PpobFinanceController;
use App\Http\Controllers\Admin\TenantAnalyticsController;
use App\Http\Controllers\Admin\TenantController;
use App\Http\Controllers\Marketplace\AuthController;
use App\Http\Controllers\Marketplace\CartController;
use App\Http\Controllers\Marketplace\ChatController as CustomerChatController;
use App\Http\Controllers\Marketplace\CheckoutController;
use App\Http\Controllers\Marketplace\CustomerController as MarketplaceCustomerController;
use App\Http\Controllers\Marketplace\MarketplaceController;
use App\Http\Controllers\Marketplace\OrderController as MarketplaceOrderController;
use App\Http\Controllers\Marketplace\PpobController;
use App\Http\Controllers\Marketplace\RajaOngkirController;
use App\Http\Controllers\Marketplace\ReviewController as MarketplaceReviewController;
use App\Http\Controllers\RegisterStoreController;
use App\Http\Controllers\Seo\SitemapController;
use App\Http\Controllers\Webhook\MidtransController;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Route;

// ─── Public Legal & SEO Endpoints ──────────────────────────────────────

Route::get('/sitemap.xml', [SitemapController::class, 'index'])->name('seo.sitemap');
Route::view('/privacy-policy', 'legal.privacy-policy')->name('legal.privacy-policy');
Route::view('/delete-account', 'legal.delete-account')->name('legal.delete-account');
Route::post('/delete-account', function (Request $request) {
    $validated = $request->validate([
        'email' => ['required', 'email', 'max:255'],
        'store_name' => ['nullable', 'string', 'max:160'],
        'reason' => ['nullable', 'string', 'max:1000'],
    ]);

    Log::info('Account deletion request submitted', [
        'email' => strtolower(trim($validated['email'])),
        'store_name' => $validated['store_name'] ?? null,
        'reason' => $validated['reason'] ?? null,
        'ip' => $request->ip(),
    ]);

    return back()->with(
        'status',
        'Permintaan penghapusan akun untuk '.$validated['email'].' telah diterima. Tim Mejakas akan memverifikasi dan memprosesnya maksimal dalam 7 hari kerja.',
    );
})->middleware('throttle:5,10')->name('legal.delete-account.store');

// ─── Marketplace Routes (tenant context cleared) ───────────────────────

Route::middleware('marketplace.context')->group(function () {

    Route::controller(MarketplaceController::class)->group(function () {
        Route::get('/', 'landing')->name('home');
        Route::get('/all-products', 'allProducts')->name('marketplace.products');
        Route::get('/flash-sale', 'flashSaleList')->name('marketplace.flash-sale');
        Route::get('/stores', 'stores')->name('marketplace.stores');
        Route::get('/store/{slug}', 'store')->name('marketplace.store');
        Route::get('/store/{slug}/products/{productSlug}', 'product')->name('marketplace.product');
    });

    Route::middleware('guest')->group(function () {
        Route::get('/customer/register', [AuthController::class, 'showRegister'])->name('marketplace.register');
        Route::get('/customer/login', [AuthController::class, 'showLogin'])->name('marketplace.login');
        Route::post('/customer/register', [AuthController::class, 'register'])->name('marketplace.register.store');
        Route::post('/customer/login', [AuthController::class, 'login'])->name('marketplace.login.store');
        Route::get('/customer/forgot-password', [AuthController::class, 'showForgotPassword'])->name('marketplace.forgot-password');
        Route::post('/customer/forgot-password', [AuthController::class, 'sendResetLink'])->name('marketplace.forgot-password.store');
        Route::get('/customer/reset-password/{token}', [AuthController::class, 'showResetPassword'])->name('marketplace.reset-password');
        Route::post('/customer/reset-password', [AuthController::class, 'resetPassword'])->name('marketplace.reset-password.store');
    });

    Route::middleware('auth')->group(function () {
        Route::get('/customer/dashboard', [MarketplaceCustomerController::class, 'dashboard'])->name('marketplace.customer.dashboard');
        Route::get('/customer/buka-toko', [MarketplaceCustomerController::class, 'showCreateStore'])->name('customer.buka-toko');
        Route::post('/customer/buka-toko', [MarketplaceCustomerController::class, 'createStore'])->name('customer.buka-toko.store');
        Route::post('/customer/address', [MarketplaceCustomerController::class, 'storeAddress'])->name('marketplace.customer.address.store');
        Route::put('/customer/address/{address}', [MarketplaceCustomerController::class, 'updateAddress'])->name('marketplace.customer.address.update');
        Route::delete('/customer/address/{address}', [MarketplaceCustomerController::class, 'destroyAddress'])->name('marketplace.customer.address.destroy');

        Route::put('/customer/profile', [MarketplaceCustomerController::class, 'updateProfile'])->name('marketplace.customer.profile.update');
        Route::put('/customer/password', [MarketplaceCustomerController::class, 'updatePassword'])->name('marketplace.customer.password.update');
        Route::post('/customer/avatar', [MarketplaceCustomerController::class, 'uploadAvatar'])->name('marketplace.customer.avatar.upload');

        Route::post('/customer/bank-account', [MarketplaceCustomerController::class, 'storeBankAccount'])->name('marketplace.customer.bank-account.store');
        Route::put('/customer/bank-account/{bankAccount}', [MarketplaceCustomerController::class, 'updateBankAccount'])->name('marketplace.customer.bank-account.update');
        Route::delete('/customer/bank-account/{bankAccount}', [MarketplaceCustomerController::class, 'destroyBankAccount'])->name('marketplace.customer.bank-account.destroy');

        Route::get('/cart', [CartController::class, 'index'])->name('marketplace.cart');
        Route::post('/cart/add', [CartController::class, 'add'])->name('marketplace.cart.add');
        Route::post('/cart/{cart}/update', [CartController::class, 'update'])->name('marketplace.cart.update');
        Route::delete('/cart/{cart}', [CartController::class, 'remove'])->name('marketplace.cart.remove');

        Route::get('/checkout', [CheckoutController::class, 'index'])->name('marketplace.checkout');
        Route::post('/checkout/process', [CheckoutController::class, 'process'])->name('marketplace.checkout.process');

        Route::get('/customer/orders', [MarketplaceCustomerController::class, 'dashboard'])->defaults('initialSection', 'transaksi')->name('marketplace.orders');
        Route::get('/customer/settings', [MarketplaceCustomerController::class, 'dashboard'])->defaults('initialSection', 'pengaturan')->name('marketplace.customer.settings');
        Route::get('/customer/notifications', [MarketplaceCustomerController::class, 'dashboard'])->defaults('initialSection', 'notifications')->name('marketplace.customer.notifications');
        Route::get('/customer/orders/{order}/payment', [MarketplaceOrderController::class, 'payment'])->name('marketplace.orders.payment');
        Route::post('/customer/orders/{order}/pay', [MarketplaceOrderController::class, 'pay'])->name('marketplace.orders.pay');
        Route::post('/customer/orders/{order}/cancel', [MarketplaceOrderController::class, 'cancel'])->name('marketplace.orders.cancel');
        Route::get('/customer/orders/{order}', [MarketplaceOrderController::class, 'show'])->name('marketplace.orders.show');
        Route::get('/customer/orders/{order}/review', [MarketplaceReviewController::class, 'create'])->name('marketplace.reviews.create');
        Route::post('/customer/orders/{order}/review', [MarketplaceReviewController::class, 'store'])->name('marketplace.reviews.store');

        Route::post('/customer/complaints', [MarketplaceCustomerController::class, 'storeComplaint'])->name('marketplace.complaints.store');
        Route::delete('/customer/complaints/{complaint}', [MarketplaceCustomerController::class, 'cancelComplaint'])->name('marketplace.complaints.cancel');

        Route::get('/rajaongkir/provinces', [RajaOngkirController::class, 'provinces'])->name('marketplace.rajaongkir.provinces');
        Route::get('/rajaongkir/cities/{provinceId}', [RajaOngkirController::class, 'cities'])->name('marketplace.rajaongkir.cities');
        Route::get('/rajaongkir/districts/{cityId}', [RajaOngkirController::class, 'districts'])->name('marketplace.rajaongkir.districts');
        Route::post('/rajaongkir/cost', [RajaOngkirController::class, 'cost'])->name('marketplace.rajaongkir.cost')->middleware('throttle:30,1');

        Route::get('/ppob', [PpobController::class, 'index'])->name('marketplace.ppob');
        Route::get('/ppob/{category}', [PpobController::class, 'products'])->name('marketplace.ppob.products');
        Route::post('/ppob/inquiry', [PpobController::class, 'inquiry'])->middleware('throttle:20,1')->name('marketplace.ppob.inquiry');
        Route::post('/ppob/order', [PpobController::class, 'order'])->middleware('throttle:10,5')->name('marketplace.ppob.order');
        Route::get('/ppob/orders/history', [PpobController::class, 'orders'])->name('marketplace.ppob.orders');

        Route::get('/customer/conversations', [CustomerChatController::class, 'index'])->name('marketplace.chat.index');
        Route::get('/customer/conversations/{conversation}', [CustomerChatController::class, 'show'])->name('marketplace.chat.show');
        Route::post('/customer/conversations/start/{tenant:slug}', [CustomerChatController::class, 'start'])->name('marketplace.chat.start');
        Route::post('/customer/conversations/{conversation}/messages', [CustomerChatController::class, 'sendMessage'])->name('marketplace.chat.send');

        Route::post('/customer/logout', [AuthController::class, 'logout'])->name('marketplace.logout');
    });
});

// ─── Midtrans & Digiflazz Webhooks ─────────────────────────────────────────

Route::post('/webhook/midtrans', [MidtransController::class, 'notification'])
    ->middleware('throttle:60,1')
    ->name('webhook.midtrans');

Route::post('/webhook/digiflazz', [\App\Http\Controllers\Webhook\DigiflazzWebhookController::class, 'handle'])
    ->middleware('throttle:120,1')
    ->name('webhook.digiflazz');

// ─── Old landing / auth routes ─────────────────────────────────────────────

Route::post('register/store', RegisterStoreController::class)
    ->middleware('throttle:10,10')
    ->name('stores.register');

Route::name('admin.')->group(function () {
    $adminLoginPath = trim((string) config('admin.login_path', 'admin/login'), '/') ?: 'admin/login';

    Route::middleware(['guest', 'central.context'])->group(function () use ($adminLoginPath) {
        Route::get($adminLoginPath, [LoginController::class, 'create'])->name('login');
        Route::post($adminLoginPath, [LoginController::class, 'store'])->middleware('throttle:login');
    });

    Route::middleware([
        'auth',
        'verified',
        'central.context',
        'permission:manage-tenants',
        'admin.session-fresh',
    ])->group(function () {
        Route::get('admin/dashboard', [AdminDashboardController::class, 'index'])->name('dashboard');
        Route::get('admin/dashboard/export', [AdminDashboardController::class, 'export'])->name('dashboard.export');
        Route::get('admin/tenant-analytics', [TenantAnalyticsController::class, 'index'])->name('tenant-analytics.index');
        Route::get('admin/ppob-finance', [PpobFinanceController::class, 'index'])->name('ppob-finance.index');
        Route::get('admin/ppob-finance/export', [PpobFinanceController::class, 'export'])->name('ppob-finance.export');
        Route::post('admin/ppob-finance/orders/{order}/mark-refunded', [PpobFinanceController::class, 'markRefunded'])->name('ppob-finance.mark-refunded');
        Route::post('admin/subscription/toggle', [TenantController::class, 'toggleSubscription'])->name('subscription.toggle');
        Route::get('admin/tenants', [TenantController::class, 'index'])->name('tenants');
        Route::post('admin/tenants/bulk-action', [TenantController::class, 'bulkAction'])->name('tenants.bulk-action');
        Route::get('admin/tenants/{tenant}/edit', [TenantController::class, 'edit'])->name('tenants.edit');
        Route::patch('admin/tenants/{tenant}', [TenantController::class, 'update'])->name('tenants.update');
        Route::post('admin/tenants/{tenant}/toggle-status', [TenantController::class, 'toggleStatus'])->name('tenants.toggle-status');
        Route::post('admin/tenants/{tenant}/reset', [TenantController::class, 'reset'])->name('tenants.reset');
        Route::get('admin/enter-store/{slug}', [TenantController::class, 'enter'])->name('enter-store');
        Route::get('admin/leave-store', [TenantController::class, 'leave'])->name('leave-store');
        Route::get('admin/audit-logs', [AuditLogController::class, 'index'])->name('audit-logs');
        Route::get('admin/marketplace/categories', [MarketplaceCategoryController::class, 'index'])->name('marketplace-categories.index');
        Route::get('admin/marketplace/categories/create', [MarketplaceCategoryController::class, 'create'])->name('marketplace-categories.create');
        Route::post('admin/marketplace/categories', [MarketplaceCategoryController::class, 'store'])->name('marketplace-categories.store');
        Route::get('admin/marketplace/categories/{id}/edit', [MarketplaceCategoryController::class, 'edit'])->name('marketplace-categories.edit');
        Route::patch('admin/marketplace/categories/{id}', [MarketplaceCategoryController::class, 'update'])->name('marketplace-categories.update');
        Route::delete('admin/marketplace/categories/{id}', [MarketplaceCategoryController::class, 'destroy'])->name('marketplace-categories.destroy');
        Route::get('admin/banner', [BannerController::class, 'show'])->name('banner.show');
        Route::patch('admin/banner', [BannerController::class, 'update'])->name('banner.update');

        Route::get('admin/flash-sales', [FlashSaleController::class, 'index'])->name('flash-sales.index');
        Route::post('admin/flash-sales', [FlashSaleController::class, 'store'])->name('flash-sales.store');
        Route::put('admin/flash-sales/{id}', [FlashSaleController::class, 'update'])->name('flash-sales.update');
        Route::delete('admin/flash-sales/{id}', [FlashSaleController::class, 'destroy'])->name('flash-sales.destroy');
    });

});

// Fallback untuk serving uploaded files ketika symlink public/storage tidak ada
// (hosting sering disable exec()/symlink() sehingga php artisan storage:link gagal)
Route::get('storage/{path}', function (string $path) {
    // Allowlist mime aman — file lain (HTML/SVG/JS) DITOLAK untuk mencegah
    // stored-XSS lewat upload gambar yang disalahgunakan.
    $safeMimeByExtension = [
        'png' => 'image/png',
        'jpg' => 'image/jpeg',
        'jpeg' => 'image/jpeg',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        'avif' => 'image/avif',
        'pdf' => 'application/pdf',
    ];

    $extension = strtolower(pathinfo($path, \PATHINFO_EXTENSION));

    if (! isset($safeMimeByExtension[$extension])) {
        abort(404);
    }

    $fullPath = storage_path('app/public/'.$path);

    if (! file_exists($fullPath)) {
        abort(404);
    }

    return response()->file($fullPath, [
        'Content-Type' => $safeMimeByExtension[$extension],
        'Cache-Control' => 'public, max-age=31536000, immutable',
        'Access-Control-Allow-Origin' => '*',
        'X-Content-Type-Options' => 'nosniff',
        'Content-Security-Policy' => "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'",
    ]);
})->where('path', '[a-zA-Z0-9_/.-]+');
