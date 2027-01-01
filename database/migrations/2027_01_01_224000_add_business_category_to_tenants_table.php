<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('tenants') && ! Schema::hasColumn('tenants', 'business_category')) {
            Schema::table('tenants', function (Blueprint $table) {
                $table->string('business_category', 40)
                    ->default('retail')
                    ->after('name')
                    ->index();
            });
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('tenants') && Schema::hasColumn('tenants', 'business_category')) {
            Schema::table('tenants', function (Blueprint $table) {
                $table->dropIndex(['business_category']);
                $table->dropColumn('business_category');
            });
        }
    }
};
