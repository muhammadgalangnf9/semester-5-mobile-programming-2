<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\DB;

class RoleSeeder extends Seeder
{
    public function run(): void
    {
        foreach ([
            1 => [
                'nama_role' => 'ketua_rt',
                'deskripsi' => 'Pengelola utama sistem RT',
            ],
            2 => [
                'nama_role' => 'warga_pj_kegiatan_dan_jadwal_ronda',
                'deskripsi' => 'Warga PJ kegiatan dan jadwal ronda',
            ],
            3 => [
                'nama_role' => 'warga_biasa',
                'deskripsi' => 'Warga dengan akses umum',
            ],
            4 => [
                'nama_role' => 'warga_pj_iuran_dan_denda_ronda',
                'deskripsi' => 'Warga PJ pengelola iuran',
            ],
        ] as $id => $role) {
            $values = [...$role, 'updated_at' => now()];
            $query = DB::table('role')->where('id', $id);

            if ($query->exists()) {
                $query->update($values);
            } else {
                DB::table('role')->insert([
                    'id' => $id,
                    ...$values,
                    'created_at' => now(),
                ]);
            }
        }
    }
}
