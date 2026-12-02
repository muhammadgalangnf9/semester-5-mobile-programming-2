<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('iuran', function (Blueprint $table) {
            $table->unsignedSmallInteger('tahun')->nullable()->after('nominal_per_bulan');
            $table->index(['jenis_iuran', 'tahun'], 'iuran_jenis_tahun_index');
        });

        DB::table('iuran')
            ->where(function ($query) {
                $query->where('jenis_iuran', 'sampah')
                    ->orWhereNotNull('nominal_per_bulan');
            })
            ->whereNull('tahun')
            ->update(['tahun' => 2026]);
    }

    public function down(): void
    {
        Schema::table('iuran', function (Blueprint $table) {
            $table->dropIndex('iuran_jenis_tahun_index');
            $table->dropColumn('tahun');
        });
    }
};
