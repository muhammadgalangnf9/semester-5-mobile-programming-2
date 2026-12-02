<?php

namespace Tests\Unit;

use App\Models\Pengguna;
use PHPUnit\Framework\TestCase;

class PenggunaAksesTest extends TestCase
{
    public function test_ketua_rt_can_read_and_approve_without_crud_access(): void
    {
        $pengguna = new Pengguna(['role_id' => 1]);

        $this->assertSame([
            'dashboard' => ['read'],
            'kelola_warga' => ['create', 'read', 'update', 'delete'],
            'pengumuman' => ['read'],
            'jadwal_ronda' => ['read'],
            'kegiatan' => ['read', 'approve'],
            'iuran' => ['read'],
            'denda_ronda' => ['read'],
        ], $pengguna->daftarAkses());
    }

    public function test_warga_pj_can_crud_menus_assigned_to_them(): void
    {
        $pengguna = new Pengguna(['role_id' => 2]);

        $this->assertSame([
            'dashboard' => ['read'],
            'kelola_warga' => [],
            'pengumuman' => ['create', 'read', 'update', 'delete'],
            'jadwal_ronda' => ['create', 'read', 'update', 'delete'],
            'kegiatan' => ['create', 'read', 'update', 'delete'],
            'iuran' => ['read'],
            'denda_ronda' => ['read'],
        ], $pengguna->daftarAkses());
    }

    public function test_warga_biasa_has_read_only_access(): void
    {
        $pengguna = new Pengguna(['role_id' => 3]);

        $this->assertSame([
            'dashboard' => ['read'],
            'kelola_warga' => [],
            'pengumuman' => ['read'],
            'jadwal_ronda' => ['read'],
            'kegiatan' => ['read'],
            'iuran' => ['read'],
            'denda_ronda' => ['read'],
        ], $pengguna->daftarAkses());
    }

    public function test_warga_pj_iuran_dan_denda_ronda_can_manage_iuran_and_denda_ronda(): void
    {
        $pengguna = new Pengguna(['role_id' => 4]);

        $this->assertSame([
            'dashboard' => ['read'],
            'kelola_warga' => [],
            'pengumuman' => ['read'],
            'jadwal_ronda' => ['read'],
            'kegiatan' => ['read'],
            'iuran' => ['create', 'read', 'update'],
            'denda_ronda' => ['create', 'read', 'update'],
        ], $pengguna->daftarAkses());
    }
}
