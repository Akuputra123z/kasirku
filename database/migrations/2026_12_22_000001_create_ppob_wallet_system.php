<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasColumn('tenants', 'ppob_balance')) {
            Schema::table('tenants', function (Blueprint $table) {
                $table->decimal('ppob_balance', 15, 2)->default(0)->after('subscription_status');
            });
        }

        if (! Schema::hasColumn('orders', 'ppob_platform_margin')) {
            Schema::table('orders', function (Blueprint $table) {
                $table->decimal('ppob_platform_margin', 15, 2)->default(0)->after('ppob_markup');
            });
        }

        if (! Schema::hasTable('ppob_wallet_ledgers')) {
            Schema::create('ppob_wallet_ledgers', function (Blueprint $table) {
                $table->id();
                $table->foreignId('tenant_id')->constrained()->cascadeOnDelete();
                $table->foreignId('user_id')->nullable()->constrained()->nullOnDelete();
                $table->foreignId('order_id')->nullable()->constrained()->nullOnDelete();
                $table->enum('type', ['topup', 'debit', 'refund', 'adjustment']);
                $table->decimal('amount', 15, 2);
                $table->decimal('balance_before', 15, 2)->default(0);
                $table->decimal('balance_after', 15, 2)->default(0);
                $table->string('reference_code', 100)->unique();
                $table->enum('status', ['pending', 'completed', 'failed'])->default('completed');
                $table->string('payment_method', 50)->nullable();
                $table->string('midtrans_order_id', 100)->nullable()->index();
                $table->string('midtrans_transaction_id', 100)->nullable();
                $table->json('payment_payload')->nullable();
                $table->string('notes', 255)->nullable();
                $table->timestamps();

                $table->index(['tenant_id', 'created_at']);
                $table->index(['tenant_id', 'type', 'status']);
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('ppob_wallet_ledgers');

        if (Schema::hasColumn('orders', 'ppob_platform_margin')) {
            Schema::table('orders', function (Blueprint $table) {
                $table->dropColumn('ppob_platform_margin');
            });
        }

        if (Schema::hasColumn('tenants', 'ppob_balance')) {
            Schema::table('tenants', function (Blueprint $table) {
                $table->dropColumn('ppob_balance');
            });
        }
    }
};
