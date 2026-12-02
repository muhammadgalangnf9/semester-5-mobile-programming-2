<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('iuran', function (Blueprint $table) {
            $table->string('jenis_iuran', 20)->default('kegiatan')->after('kegiatan_custom');
            $table->unsignedBigInteger('nominal_per_bulan')->nullable()->after('jenis_iuran');
        });
    }

    public function down(): void
    {
        Schema::table('iuran', function (Blueprint $table) {
            $table->dropColumn(['jenis_iuran', 'nominal_per_bulan']);
        });
    }
};
