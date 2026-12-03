<?php

namespace Tests\Feature;

use App\Http\Controllers\Api\KetuaRT\DashboardApiController;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase as ApplicationTestCase;

class KetuaRTDashboardApiTest extends ApplicationTestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        config([
            'database.default' => 'sqlite',
            'database.connections.sqlite.database' => ':memory:',
        ]);
        DB::purge('sqlite');

        Schema::connection('sqlite')->create('role', function (Blueprint $table) {
            $table->id();
            $table->string('nama_role');
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('pengguna', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('role_id');
            $table->string('nama');
            $table->string('status');
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('kegiatan', function (Blueprint $table) {
            $table->id();
            $table->string('status');
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('pengumuman', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('pengguna_id')->nullable();
            $table->string('status');
            $table->dateTime('diterbitkan_pada')->nullable();
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('log_aktivitas', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('pengguna_id')->nullable();
            $table->string('aktivitas')->nullable();
            $table->text('deskripsi')->nullable();
            $table->timestamps();
        });
    }

    public function test_dashboard_counts_pending_announcements_separately_from_published(): void
    {
        DB::table('role')->insert([
            ['id' => 1, 'nama_role' => 'ketua_rt', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 2, 'nama_role' => 'warga_pj_kegiatan_dan_jadwal_ronda', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 3, 'nama_role' => 'warga_biasa', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 4, 'nama_role' => 'warga_pj_iuran_dan_denda_ronda', 'created_at' => now(), 'updated_at' => now()],
        ]);
        DB::table('pengguna')->insert([
            ['id' => 1, 'role_id' => 1, 'nama' => 'Ketua RT', 'status' => 'aktif', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 2, 'role_id' => 2, 'nama' => 'PJ Ronda', 'status' => 'aktif', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 3, 'role_id' => 3, 'nama' => 'Warga', 'status' => 'nonaktif', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 4, 'role_id' => 4, 'nama' => 'PJ Iuran', 'status' => 'aktif', 'created_at' => now(), 'updated_at' => now()],
        ]);
        DB::table('pengumuman')->insert([
            [
                'pengguna_id' => 1,
                'status' => 'menunggu_persetujuan',
                'diterbitkan_pada' => null,
                'created_at' => now(),
                'updated_at' => now(),
            ],
            [
                'pengguna_id' => 1,
                'status' => 'menunggu_persetujuan',
                'diterbitkan_pada' => null,
                'created_at' => now(),
                'updated_at' => now(),
            ],
            [
                'pengguna_id' => 1,
                'status' => 'terbit',
                'diterbitkan_pada' => now(),
                'created_at' => now(),
                'updated_at' => now(),
            ],
        ]);

        $response = app(DashboardApiController::class)->index(
            Request::create('/api/ketua-rt/dashboard', 'GET')
        );
        $data = $response->getData(true)['data'];

        $this->assertSame(3, $data['total_warga_aktif']);
        $this->assertSame(1, $data['total_warga_nonaktif']);
        $this->assertSame(2, $data['total_pengumuman_menunggu_persetujuan']);
        $this->assertCount(1, $data['pengumuman_terbaru']);
    }
}
