<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        $this->makeUserIdNullableWithNullOnDelete('stock_movements');
        $this->makeUserIdNullableWithNullOnDelete('purchase_orders');
    }

    public function down(): void
    {
        // Tidak perlu mengembalikan constraint RESTRICT agar penghapusan akun tetap aman.
    }

    private function makeUserIdNullableWithNullOnDelete(string $tableName): void
    {
        if (! Schema::hasTable($tableName) || ! Schema::hasColumn($tableName, 'user_id')) {
            return;
        }

        $driver = DB::connection()->getDriverName();

        if (in_array($driver, ['mysql', 'mariadb'], true)) {
            $dbName = DB::connection()->getDatabaseName();
            $constraints = DB::select(
                'SELECT CONSTRAINT_NAME FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA = ? AND TABLE_NAME = ? AND COLUMN_NAME = ? AND REFERENCED_TABLE_NAME IS NOT NULL',
                [$dbName, $tableName, 'user_id'],
            );

            foreach ($constraints as $row) {
                $fkName = $row->CONSTRAINT_NAME ?? null;
                if (is_string($fkName) && $fkName !== '') {
                    DB::statement("ALTER TABLE `{$tableName}` DROP FOREIGN KEY `{$fkName}`");
                }
            }

            DB::statement("ALTER TABLE `{$tableName}` MODIFY COLUMN `user_id` BIGINT UNSIGNED NULL");
            DB::statement(
                "ALTER TABLE `{$tableName}` ADD CONSTRAINT `{$tableName}_user_id_foreign` FOREIGN KEY (`user_id`) REFERENCES `users`(`id`) ON DELETE SET NULL",
            );

            return;
        }

        // SQLite / PostgreSQL fallback
        try {
            Schema::table($tableName, function (Blueprint $table) {
                $table->dropForeign(['user_id']);
            });
        } catch (\Throwable) {
            // Abaikan jika nama FK berbeda atau tidak ada.
        }

        Schema::table($tableName, function (Blueprint $table) {
            $table->unsignedBigInteger('user_id')->nullable()->change();
        });

        try {
            Schema::table($tableName, function (Blueprint $table) {
                $table->foreign('user_id')->references('id')->on('users')->nullOnDelete();
            });
        } catch (\Throwable) {
            // Abaikan jika FK sudah terpasang.
        }
    }
};
