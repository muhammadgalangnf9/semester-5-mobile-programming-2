<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        DB::table('role')
            ->where('nama_role', 'warga_pj_iuran')
            ->update([
                'nama_role' => 'warga_pj_iuran_dan_denda_ronda',
                'updated_at' => now(),
            ]);
    }

    public function down(): void
    {
        DB::table('role')
            ->where('nama_role', 'warga_pj_iuran_dan_denda_ronda')
            ->update([
                'nama_role' => 'warga_pj_iuran',
                'updated_at' => now(),
            ]);
    }
};
