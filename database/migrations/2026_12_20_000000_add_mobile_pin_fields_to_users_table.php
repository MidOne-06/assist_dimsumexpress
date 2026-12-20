<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->string('mobile_pin_hash')->nullable()->after('password');
            $table->string('mobile_pin_device')->nullable()->after('mobile_pin_hash');
            $table->unsignedTinyInteger('mobile_pin_failed_attempts')->default(0)->after('mobile_pin_device');
            $table->timestamp('mobile_pin_locked_until')->nullable()->after('mobile_pin_failed_attempts');
        });
    }

    public function down(): void
    {
        Schema::table('users', function (Blueprint $table): void {
            $table->dropColumn([
                'mobile_pin_hash',
                'mobile_pin_device',
                'mobile_pin_failed_attempts',
                'mobile_pin_locked_until',
            ]);
        });
    }
};
