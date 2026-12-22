<?php

use App\Models\Order;
use App\Models\Tenant;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Spatie\Permission\Models\Permission;

uses(RefreshDatabase::class);

it('renders Admin PPOB Finance reconciliation page, exports CSV, and marks pending refund as refunded', function () {
    Permission::firstOrCreate(['name' => 'manage-tenants', 'guard_name' => 'web']);

    $admin = User::factory()->create(['email_verified_at' => now()]);
    $admin->givePermissionTo('manage-tenants');

    $tenant = Tenant::create([
        'name' => 'Toko Sejahtera',
        'slug' => 'toko-sejahtera',
        'email' => 'sejahtera@example.com',
        'subscription_status' => 'active',
        'ppob_balance' => 150000,
    ]);

    Order::create([
        'type' => 'ppob',
        'order_number' => 'PPOB-B2B-001',
        'user_id' => $admin->id,
        'tenant_id' => $tenant->id,
        'status' => 'completed',
        'subtotal' => 22000,
        'shipping_cost' => 0,
        'total' => 22000,
        'payment_status' => 'paid',
        'shipping_address' => 'PPOB',
        'recipient_name' => 'Kasir',
        'recipient_phone' => '08123456789',
        'customer_phone' => '32121533296',
        'ppob_buyer_sku_code' => 'pln20',
        'ppob_seller_price' => 20100,
        'ppob_markup' => 1500,
        'ppob_platform_margin' => 400,
        'digiflazz_status' => 'Sukses',
    ]);

    $refundOrder = Order::create([
        'type' => 'ppob',
        'order_number' => 'PPOB-REFUND-001',
        'user_id' => $admin->id,
        'tenant_id' => $tenant->id,
        'status' => 'cancelled',
        'subtotal' => 21800,
        'shipping_cost' => 0,
        'total' => 21800,
        'payment_status' => 'refund_pending',
        'midtrans_order_id' => 'PPOB-REFUND-001',
        'shipping_address' => 'PPOB',
        'recipient_name' => 'Pembeli',
        'recipient_phone' => '08123456789',
        'customer_phone' => '32121533296',
        'ppob_buyer_sku_code' => 'pln20',
        'digiflazz_status' => 'failed',
        'digiflazz_message' => 'Provider gagal',
    ]);

    Cache::put('admin:digiflazz:balance:v2', 500000.0, 120);

    $this->actingAs($admin)
        ->get('/admin/ppob-finance')
        ->assertOk();

    $csv = $this->actingAs($admin)
        ->get('/admin/ppob-finance/export?month='.now()->format('Y-m'))
        ->assertOk()
        ->streamedContent();

    expect($csv)->toContain('PPOB-B2B-001')
        ->and($csv)->toContain('400');

    $this->actingAs($admin)
        ->post("/admin/ppob-finance/orders/{$refundOrder->id}/mark-refunded")
        ->assertRedirect();

    expect($refundOrder->fresh()->payment_status)->toBe('refunded');
});
