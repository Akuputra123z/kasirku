<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('customer_receivables')) {
            Schema::create('customer_receivables', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('tenant_id')->index();
                $table->foreignId('customer_id')->constrained('customers')->cascadeOnDelete();
                $table->foreignId('transaction_id')->nullable()->constrained('transactions')->nullOnDelete();
                $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
                $table->string('invoice_code', 60);
                $table->decimal('total_amount', 14, 2);
                $table->decimal('paid_amount', 14, 2)->default(0);
                $table->decimal('remaining_amount', 14, 2);
                $table->string('status', 20)->default('unpaid'); // unpaid | partial | paid
                $table->date('due_date')->nullable();
                $table->string('notes', 300)->nullable();
                $table->timestamps();

                $table->index(['tenant_id', 'customer_id', 'status'], 'receivables_tenant_cust_status_idx');
                $table->index(['tenant_id', 'status'], 'receivables_tenant_status_idx');
            });
        }

        if (! Schema::hasTable('customer_receivable_payments')) {
            Schema::create('customer_receivable_payments', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('tenant_id')->index();
                $table->foreignId('receivable_id')->constrained('customer_receivables')->cascadeOnDelete();
                $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
                $table->foreignId('shift_id')->nullable()->constrained('shifts')->nullOnDelete();
                $table->decimal('amount', 14, 2);
                $table->string('payment_method', 40)->default('Tunai');
                $table->string('notes', 300)->nullable();
                $table->timestamp('paid_at')->useCurrent();
                $table->timestamps();

                $table->index(['tenant_id', 'shift_id'], 'receivable_payments_tenant_shift_idx');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('customer_receivable_payments');
        Schema::dropIfExists('customer_receivables');
    }
};
