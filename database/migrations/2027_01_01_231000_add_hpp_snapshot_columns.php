<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('transaction_details') && ! Schema::hasColumn('transaction_details', 'cost_price')) {
            Schema::table('transaction_details', function (Blueprint $table) {
                $table->decimal('cost_price', 12, 2)
                    ->nullable()
                    ->after('price');
            });
        }

        if (Schema::hasTable('stock_movements') && ! Schema::hasColumn('stock_movements', 'unit_cost')) {
            Schema::table('stock_movements', function (Blueprint $table) {
                $table->decimal('unit_cost', 12, 2)
                    ->nullable()
                    ->after('quantity');
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('transaction_details') && Schema::hasColumn('transaction_details', 'cost_price')) {
            Schema::table('transaction_details', function (Blueprint $table) {
                $table->dropColumn('cost_price');
            });
        }

        if (Schema::hasTable('stock_movements') && Schema::hasColumn('stock_movements', 'unit_cost')) {
            Schema::table('stock_movements', function (Blueprint $table) {
                $table->dropColumn('unit_cost');
            });
        }
    }
};
