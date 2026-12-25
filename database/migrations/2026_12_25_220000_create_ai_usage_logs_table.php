<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (! Schema::hasTable('ai_usage_logs')) {
            Schema::create('ai_usage_logs', function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('tenant_id')->index();
                $table->foreignId('user_id')->nullable()->constrained('users')->nullOnDelete();
                $table->string('feature', 40)->default('pos_vision_scan');
                $table->string('model', 80)->default('gemini-3.5-flash-lite');
                $table->unsignedSmallInteger('matched_items')->default(0);
                $table->unsignedInteger('prompt_tokens')->default(0);
                $table->unsignedInteger('output_tokens')->default(0);
                $table->unsignedInteger('latency_ms')->default(0);
                $table->string('status', 20)->default('success'); // success | empty | failed
                $table->timestamp('created_at')->useCurrent();

                $table->index(['tenant_id', 'feature', 'created_at'], 'ai_usage_tenant_feature_date_idx');
            });
        }
    }

    public function down(): void
    {
        Schema::dropIfExists('ai_usage_logs');
    }
};
