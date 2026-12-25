<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('cash_expenses')) {
            Schema::create('cash_expenses', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('tenant_id')->index();
                $table->foreignId('shift_id')->nullable()->constrained('shifts')->nullOnDelete();
                $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
                $table->string('category', 40)->default('Operasional');
                $table->decimal('amount', 14, 2);
                $table->string('notes', 300);
                $table->timestamp('expense_date')->useCurrent();
                $table->timestamps();

                $table->index(['tenant_id', 'expense_date'], 'cash_expenses_tenant_date_idx');
                $table->index(['tenant_id', 'shift_id'], 'cash_expenses_tenant_shift_idx');
            });
        }

        Schema::table('transactions', function (Blueprint $table) {
            if (! Schema::hasColumn('transactions', 'voided_at')) {
                $table->timestamp('voided_at')->nullable()->after('status');
            }
            if (! Schema::hasColumn('transactions', 'voided_by')) {
                $table->foreignId('voided_by')->nullable()->after('voided_at')->constrained('users')->nullOnDelete();
            }
            if (! Schema::hasColumn('transactions', 'void_reason')) {
                $table->string('void_reason', 300)->nullable()->after('voided_by');
            }
        });
    }

    public function down(): void
    {
        Schema::table('transactions', function (Blueprint $table) {
            if (Schema::hasColumn('transactions', 'voided_by')) {
                $table->dropConstrainedForeignId('voided_by');
            }
            if (Schema::hasColumn('transactions', 'void_reason')) {
                $table->dropColumn('void_reason');
            }
            if (Schema::hasColumn('transactions', 'voided_at')) {
                $table->dropColumn('voided_at');
            }
        });

        Schema::dropIfExists('cash_expenses');
    }
};
