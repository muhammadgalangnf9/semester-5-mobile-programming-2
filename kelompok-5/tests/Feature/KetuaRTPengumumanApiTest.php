<?php

namespace Tests\Feature;

use App\Http\Controllers\Api\KetuaRT\PengumumanApiController;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase as ApplicationTestCase;

class KetuaRTPengumumanApiTest extends ApplicationTestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        config([
            'database.default' => 'sqlite',
            'database.connections.sqlite.database' => ':memory:',
        ]);
        DB::purge('sqlite');

        Schema::connection('sqlite')->create('pengguna', function (Blueprint $table) {
            $table->id();
            $table->string('nama');
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('pengumuman', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('pengguna_id');
            $table->unsignedBigInteger('pengubah_id')->nullable();
            $table->unsignedBigInteger('disetujui_oleh')->nullable();
            $table->string('judul');
            $table->text('isi');
            $table->string('status');
            $table->dateTime('diterbitkan_pada')->nullable();
            $table->dateTime('dinonaktifkan_pada')->nullable();
            $table->text('catatan_persetujuan')->nullable();
            $table->timestamps();
        });

        DB::table('pengguna')->insert([
            'id' => 1,
            'nama' => 'Warga PJ',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        foreach (['menunggu_persetujuan', 'ditolak', 'terbit'] as $status) {
            DB::table('pengumuman')->insert([
                'pengguna_id' => 1,
                'judul' => "Pengumuman {$status}",
                'isi' => 'Isi pengumuman',
                'status' => $status,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
    }

    public function test_rejected_announcements_remain_visible_to_ketua_rt(): void
    {
        $controller = app(PengumumanApiController::class);
        $response = $controller->index(
            Request::create('/api/ketua-rt/pengumuman', 'GET')
        );
        $statuses = array_column($response->getData(true)['data'], 'status');

        $this->assertSame(
            ['menunggu_persetujuan', 'ditolak', 'terbit'],
            $statuses
        );

        $filtered = $controller->index(
            Request::create(
                '/api/ketua-rt/pengumuman',
                'GET',
                ['status' => 'ditolak']
            )
        );
        $this->assertSame(
            ['ditolak'],
            array_column($filtered->getData(true)['data'], 'status')
        );

        $detail = $controller->show(2);
        $this->assertSame('ditolak', $detail->getData(true)['data']['status']);
    }
}
