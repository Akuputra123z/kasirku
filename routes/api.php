<?php

use App\Http\Controllers\Api\V1\AccountSettingsController;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CatalogController;
use App\Http\Controllers\Api\V1\CustomerController;
use App\Http\Controllers\Api\V1\DashboardController;
use App\Http\Controllers\Api\V1\PosController;
use App\Http\Controllers\Api\V1\PpobController;
use App\Http\Controllers\Api\V1\PromoController;
use App\Http\Controllers\Api\V1\ReportController;
use App\Http\Controllers\Api\V1\ShiftController;
use App\Http\Controllers\Api\V1\StaffController;
use App\Http\Controllers\Api\V1\SyncStateController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->name('api.v1.')->group(function () {
    Route::post('auth/login', [AuthController::class, 'login'])
        ->middleware('throttle:10,1')
        ->name('auth.login');
    Route::get('auth/google-config', [AuthController::class, 'googleConfig'])
        ->middleware('throttle:30,1')
        ->name('auth.google-config');
    Route::post('auth/google', [AuthController::class, 'googleLogin'])
        ->middleware('throttle:10,1')
        ->name('auth.google');
    Route::post('auth/google-register', [AuthController::class, 'googleRegister'])
        ->middleware('throttle:5,10')
        ->name('auth.google-register');
    Route::post('auth/register', [AuthController::class, 'register'])
        ->middleware('throttle:5,10')
        ->name('auth.register');
    Route::post('auth/verify-otp', [AuthController::class, 'verifyOtp'])
        ->middleware('throttle:10,1')
        ->name('auth.verify-otp');
    Route::post('auth/resend-otp', [AuthController::class, 'resendOtp'])
        ->middleware('throttle:5,5')
        ->name('auth.resend-otp');
    Route::post('auth/forgot-password', [AuthController::class, 'forgotPassword'])
        ->middleware('throttle:5,5')
        ->name('auth.forgot-password');
    Route::post('auth/reset-password', [AuthController::class, 'resetPassword'])
        ->middleware('throttle:10,5')
        ->name('auth.reset-password');

    Route::middleware(['auth:sanctum', 'tenant.from-user', 'tenant.active'])->group(function () {
        Route::get('auth/me', [AuthController::class, 'me'])->name('auth.me');
        Route::post('auth/logout', [AuthController::class, 'logout'])->name('auth.logout');
        Route::get('sync-state', SyncStateController::class)->name('sync-state');

        Route::put('account/profile', [AccountSettingsController::class, 'updateProfile'])->name('account.profile.update');
        Route::put('account/password', [AccountSettingsController::class, 'updatePassword'])->name('account.password.update');
        Route::post('account/delete/send-otp', [AccountSettingsController::class, 'sendDeleteAccountOtp'])
            ->middleware('throttle:5,5')
            ->name('account.delete.send-otp');
        Route::post('account/delete', [AccountSettingsController::class, 'deleteAccount'])
            ->middleware('throttle:10,5')
            ->name('account.delete');
        Route::match(['put', 'post'], 'store/profile', [AccountSettingsController::class, 'updateStore'])->name('store.profile.update');

        Route::get('dashboard', [DashboardController::class, 'index'])->name('dashboard');
        Route::get('reports', [ReportController::class, 'index'])->name('reports.index');

        Route::get('shifts/current', [ShiftController::class, 'current'])->name('shifts.current');
        Route::post('shifts/start', [ShiftController::class, 'start'])->name('shifts.start');
        Route::post('shifts/{shift}/close', [ShiftController::class, 'close'])->name('shifts.close');
        Route::post('shifts/expenses', [ShiftController::class, 'storeExpense'])->name('shifts.expenses.store');
        Route::delete('shifts/expenses/{expense}', [ShiftController::class, 'destroyExpense'])->name('shifts.expenses.destroy');

        Route::get('store/owner-pin', [AccountSettingsController::class, 'ownerPinStatus'])->name('store.owner-pin.show');
        Route::put('store/owner-pin', [AccountSettingsController::class, 'updateOwnerPin'])->name('store.owner-pin.update');

        Route::middleware('permission:manage-pos')->group(function () {
            Route::get('pos/bootstrap', [PosController::class, 'bootstrap'])->name('pos.bootstrap');
            Route::get('pos/scan/{barcode}', [PosController::class, 'scanBarcode'])->name('pos.scan');
            Route::post('pos/ai-scan', [PosController::class, 'aiScan'])->middleware('throttle:20,1')->name('pos.ai-scan');
            Route::get('pos/qris-dynamic', [PosController::class, 'dynamicQris'])->name('pos.qris-dynamic');
            Route::post('pos/transactions', [PosController::class, 'storeTransaction'])->name('pos.transactions.store');
            Route::post('store/qris', [PosController::class, 'updateStoreQris'])->name('store.qris.update');
        });

        Route::get('transactions', [PosController::class, 'transactions'])->name('transactions.index');
        Route::get('transactions/{transaction}', [PosController::class, 'showTransaction'])->name('transactions.show');
        Route::post('transactions/{transaction}/void', [PosController::class, 'voidTransaction'])->name('transactions.void');

        Route::prefix('customers')->name('customers.')->group(function () {
            Route::get('/', [CustomerController::class, 'index'])->name('index');
            Route::get('transactions', [CustomerController::class, 'transactions'])->name('transactions');
            Route::post('/', [CustomerController::class, 'store'])->name('store');
            Route::put('{customer}', [CustomerController::class, 'update'])->name('update');
            Route::delete('{customer}', [CustomerController::class, 'destroy'])->name('destroy');
            Route::get('{customer}/receivables', [CustomerController::class, 'receivables'])->name('receivables.index');
            Route::post('{customer}/receivables', [CustomerController::class, 'storeReceivable'])->name('receivables.store');
            Route::post('receivables/{receivable}/pay', [CustomerController::class, 'payReceivable'])->name('receivables.pay');
        });

        Route::prefix('promos')->name('promos.')->group(function () {
            Route::get('/', [PromoController::class, 'index'])->name('index');
            Route::post('/', [PromoController::class, 'store'])->name('store');
            Route::put('{voucher}', [PromoController::class, 'update'])->name('update');
            Route::delete('{voucher}', [PromoController::class, 'destroy'])->name('destroy');
        });

        Route::prefix('staff')->name('staff.')->group(function () {
            Route::get('/', [StaffController::class, 'index'])->name('index');
            Route::post('/', [StaffController::class, 'store'])->name('store');
            Route::put('{user}', [StaffController::class, 'update'])->name('update');
            Route::delete('{user}', [StaffController::class, 'destroy'])->name('destroy');
        });

        Route::prefix('ppob')->name('ppob.')->group(function () {
            Route::get('settings', [PpobController::class, 'settings'])->name('settings');
            Route::put('settings', [PpobController::class, 'updateSettings'])->name('settings.update');
            Route::post('sync', [PpobController::class, 'sync'])->middleware('throttle:3,2')->name('sync');
            Route::get('products', [PpobController::class, 'products'])->name('products');
            Route::post('inquiry-pln', [PpobController::class, 'inquiryPln'])->middleware('throttle:30,1')->name('inquiry-pln');
            Route::post('inquiry-bill', [PpobController::class, 'inquiryBill'])->middleware('throttle:30,1')->name('inquiry-bill');
            Route::post('purchase', [PpobController::class, 'purchase'])->middleware('throttle:20,1')->name('purchase');
            Route::get('transactions', [PpobController::class, 'transactions'])->name('transactions');
            Route::post('transactions/{order}/refresh', [PpobController::class, 'refreshTransaction'])->name('transactions.refresh');
            Route::get('wallet/ledgers', [PpobController::class, 'walletLedgers'])->name('wallet.ledgers');
            Route::post('wallet/topup', [PpobController::class, 'createTopUp'])->middleware('throttle:10,5')->name('wallet.topup');
            Route::post('wallet/topup/{ledger}/sync', [PpobController::class, 'syncTopUp'])->name('wallet.topup.sync');
        });

        Route::prefix('catalog')->name('catalog.')->group(function () {
            Route::get('/', [CatalogController::class, 'index'])->name('index');

            Route::get('products/{product}', [CatalogController::class, 'showProduct'])->name('products.show');
            Route::post('products', [CatalogController::class, 'storeProduct'])->name('products.store');
            Route::match(['put', 'post'], 'products/{product}', [CatalogController::class, 'updateProduct'])->name('products.update');
            Route::delete('products/{product}', [CatalogController::class, 'destroyProduct'])->name('products.destroy');

            Route::post('categories', [CatalogController::class, 'storeCategory'])->name('categories.store');
            Route::put('categories/{category}', [CatalogController::class, 'updateCategory'])->name('categories.update');
            Route::delete('categories/{category}', [CatalogController::class, 'destroyCategory'])->name('categories.destroy');

            Route::post('brands', [CatalogController::class, 'storeBrand'])->name('brands.store');
            Route::put('brands/{brand}', [CatalogController::class, 'updateBrand'])->name('brands.update');
            Route::delete('brands/{brand}', [CatalogController::class, 'destroyBrand'])->name('brands.destroy');
        });
    });
});
