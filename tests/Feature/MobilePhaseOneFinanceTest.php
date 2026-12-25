<?php

use App\Models\CashExpense;
use App\Models\PaymentMethod;
use App\Models\Product;
use App\Models\Shift;
use App\Models\StockMovement;
use App\Models\Tenant;
use App\Models\Transaction;
use App\Models\TransactionDetail;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

it('tracks shift cash expenses, updates expected cash, and computes real net profit in reports', function () {
    $tenant = Tenant::factory()->create([
        'name' => 'Kopi Fase 1',
        'subscription_status' => 'active',
    ]);
    $owner = User::factory()->storeOwner($tenant)->create();
    Sanctum::actingAs($owner);

    $cashMethod = PaymentMethod::create([
        'tenant_id' => $tenant->id,
        'name' => 'Tunai',
        'type' => 'cash',
        'is_active' => true,
    ]);

    $product = Product::create([
        'tenant_id' => $tenant->id,
        'name' => 'Es Kopi Aren',
        'sku' => 'KOPI-01',
        'price' => 20000,
        'cost_price' => 8000,
        'stock' => 20,
        'status' => 'active',
    ]);

    // 1. Buka shift modal awal Rp 100.000
    $startRes = $this->postJson('/api/v1/shifts/start', [
        'starting_cash' => 100000,
    ])->assertCreated();
    $shiftId = $startRes->json('shift.id');

    // 2. Transaksi 2 cup = Rp 40.000 (HPP 2 x 8.000 = Rp 16.000)
    $trx = Transaction::create([
        'tenant_id' => $tenant->id,
        'transaction_code' => 'TRX-P1-001',
        'subtotal_amount' => 40000,
        'tax_amount' => 0,
        'discount_amount' => 0,
        'total_amount' => 40000,
        'paid_amount' => 50000,
        'change_amount' => 10000,
        'payment_method_id' => $cashMethod->id,
        'user_id' => $owner->id,
        'shift_id' => $shiftId,
        'order_type' => 'take_away',
        'status' => 'completed',
    ]);

    TransactionDetail::create([
        'tenant_id' => $tenant->id,
        'transaction_id' => $trx->id,
        'product_id' => $product->id,
        'product_name' => $product->name,
        'quantity' => 2,
        'price' => 20000,
        'subtotal' => 40000,
    ]);

    // 3. Catat Kas Keluar di shift: Beli Es Batu Rp 15.000
    $this->postJson('/api/v1/shifts/expenses', [
        'category' => 'Belanja Bahan',
        'amount' => 15000,
        'notes' => 'Beli es batu kristal',
    ])->assertCreated()
        ->assertJsonPath('expected_cash', 125000); // 100.000 + 40.000 - 15.000

    // 4. Cek GET /api/v1/shifts/current menampilkan expected_cash & expenses_total
    $this->getJson('/api/v1/shifts/current')
        ->assertOk()
        ->assertJsonPath('active_shift.expected_cash', 125000)
        ->assertJsonPath('active_shift.expenses_total', 15000)
        ->assertJsonCount(1, 'active_shift.expenses');

    // 5. Cek GET /api/v1/reports menghitung Laba Kotor & Laba Bersih Riil
    // Omzet 40.000 - HPP 16.000 = Laba Kotor 24.000 - Pengeluaran 15.000 = Laba Bersih 9.000
    $this->getJson('/api/v1/reports?period=today')
        ->assertOk()
        ->assertJsonPath('summary.total_revenue', 40000)
        ->assertJsonPath('summary.total_cogs', 16000)
        ->assertJsonPath('summary.gross_profit', 24000)
        ->assertJsonPath('summary.total_expenses', 15000)
        ->assertJsonPath('summary.net_profit', 9000)
        ->assertJsonPath('expense_breakdown.0.category', 'Belanja Bahan');
});

it('requires Owner PIN to void transaction, restores stock atomically, and blocks double void', function () {
    $tenant = Tenant::factory()->create([
        'name' => 'Toko Void Test',
        'subscription_status' => 'active',
    ]);
    $owner = User::factory()->storeOwner($tenant)->create();
    Sanctum::actingAs($owner);

    $cashMethod = PaymentMethod::create([
        'tenant_id' => $tenant->id,
        'name' => 'Tunai',
        'type' => 'cash',
        'is_active' => true,
    ]);

    $product = Product::create([
        'tenant_id' => $tenant->id,
        'name' => 'Roti Bakar',
        'sku' => 'ROTI-01',
        'price' => 18000,
        'cost_price' => 9000,
        'stock' => 10,
        'status' => 'active',
    ]);

    $trx = Transaction::create([
        'tenant_id' => $tenant->id,
        'transaction_code' => 'TRX-VOID-001',
        'subtotal_amount' => 36000,
        'tax_amount' => 0,
        'discount_amount' => 0,
        'total_amount' => 36000,
        'paid_amount' => 36000,
        'change_amount' => 0,
        'payment_method_id' => $cashMethod->id,
        'user_id' => $owner->id,
        'order_type' => 'take_away',
        'status' => 'completed',
    ]);

    TransactionDetail::create([
        'tenant_id' => $tenant->id,
        'transaction_id' => $trx->id,
        'product_id' => $product->id,
        'product_name' => $product->name,
        'quantity' => 2,
        'price' => 18000,
        'subtotal' => 36000,
    ]);

    // 1. Set PIN Owner 6 digit
    $this->putJson('/api/v1/store/owner-pin', [
        'pin' => '123456',
    ])->assertOk()
        ->assertJsonPath('has_pin', true);

    // 2. Void dengan PIN salah -> ditolak 422
    $this->postJson("/api/v1/transactions/{$trx->id}/void", [
        'reason' => 'Salah input item',
        'owner_pin' => '999999',
    ])->assertStatus(422);

    // 3. Void dengan PIN benar -> sukses, status cancelled, stok 10 + 2 = 12, StockMovement tercatat
    $this->postJson("/api/v1/transactions/{$trx->id}/void", [
        'reason' => 'Salah input item',
        'owner_pin' => '123456',
    ])->assertOk()
        ->assertJsonPath('transaction.status', 'cancelled')
        ->assertJsonPath('transaction.void_reason', 'Salah input item');

    expect($product->fresh()->stock)->toBe(12);
    expect(StockMovement::where('product_id', $product->id)->where('reason', 'void_return')->count())->toBe(1);

    // 4. Double void -> ditolak 422 (stok tidak boleh bertambah lagi)
    $this->postJson("/api/v1/transactions/{$trx->id}/void", [
        'reason' => 'Coba void dua kali',
        'owner_pin' => '123456',
    ])->assertStatus(422);

    expect($product->fresh()->stock)->toBe(12);
});
