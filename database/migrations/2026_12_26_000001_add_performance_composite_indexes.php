<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('transactions') && ! Schema::hasIndex('transactions', 'transactions_tenant_status_created_idx')) {
            Schema::table('transactions', function (Blueprint $table) {
                $table->index(['tenant_id', 'status', 'created_at'], 'transactions_tenant_status_created_idx');
            });
        }

        if (Schema::hasTable('products')) {
            if (! Schema::hasIndex('products', 'products_tenant_status_stock_idx')) {
                Schema::table('products', function (Blueprint $table) {
                    $table->index(['tenant_id', 'status', 'stock'], 'products_tenant_status_stock_idx');
                });
            }

            if (! Schema::hasIndex('products', 'products_tenant_status_created_idx')) {
                Schema::table('products', function (Blueprint $table) {
                    $table->index(['tenant_id', 'status', 'created_at'], 'products_tenant_status_created_idx');
                });
            }
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('transactions') && Schema::hasIndex('transactions', 'transactions_tenant_status_created_idx')) {
            Schema::table('transactions', function (Blueprint $table) {
                $table->dropIndex('transactions_tenant_status_created_idx');
            });
        }

        if (Schema::hasTable('products')) {
            if (Schema::hasIndex('products', 'products_tenant_status_stock_idx')) {
                Schema::table('products', function (Blueprint $table) {
                    $table->dropIndex('products_tenant_status_stock_idx');
                });
            }

            if (Schema::hasIndex('products', 'products_tenant_status_created_idx')) {
                Schema::table('products', function (Blueprint $table) {
                    $table->dropIndex('products_tenant_status_created_idx');
                });
            }
        }
    }
};
