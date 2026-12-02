<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        DB::table('role')->updateOrInsert(
            ['id' => 4],
            [
                'nama_role' => 'warga_pj_iuran',
                'deskripsi' => 'Warga PJ pengelola iuran',
                'created_at' => now(),
                'updated_at' => now(),
            ]
        );
    }

    public function down(): void
    {
        $roleDigunakan = DB::table('pengguna')
            ->where('role_id', 4)
            ->exists();

        if (! $roleDigunakan) {
            DB::table('role')
                ->where('id', 4)
                ->where('nama_role', 'warga_pj_iuran')
                ->delete();
        }
    }
};
