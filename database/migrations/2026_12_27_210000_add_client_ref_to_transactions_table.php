<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('transactions') && ! Schema::hasColumn('transactions', 'client_ref')) {
            Schema::table('transactions', function (Blueprint $table) {
                $table->string('client_ref', 64)->nullable()->after('transaction_code');
                $table->unique(['tenant_id', 'client_ref'], 'transactions_tenant_client_ref_unique');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('transactions') && Schema::hasColumn('transactions', 'client_ref')) {
            Schema::table('transactions', function (Blueprint $table) {
                $table->dropUnique('transactions_tenant_client_ref_unique');
                $table->dropColumn('client_ref');
            });
        }
    }
};
