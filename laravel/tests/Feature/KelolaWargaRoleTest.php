<?php

namespace Tests\Feature;

use App\Http\Controllers\Api\KetuaRT\KelolaWargaApiController;
use App\Models\Pengguna;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class KelolaWargaRoleTest extends TestCase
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
            $table->string('nama_role')->unique();
            $table->string('deskripsi')->nullable();
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('pengguna', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('role_id');
            $table->string('nama');
            $table->string('username')->unique();
            $table->string('gang')->nullable();
            $table->string('blok')->nullable();
            $table->string('jenis_kelamin')->nullable();
            $table->string('no_hp')->nullable();
            $table->string('email')->nullable();
            $table->string('password')->nullable();
            $table->string('status')->default('aktif');
            $table->dateTime('dinonaktifkan_pada')->nullable();
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('log_aktivitas', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('pengguna_id');
            $table->string('aktivitas');
            $table->text('deskripsi');
            $table->timestamps();
        });

        foreach ([
            1 => 'ketua_rt',
            2 => 'warga_pj_kegiatan_dan_jadwal_ronda',
            3 => 'warga_biasa',
            4 => 'warga_pj_iuran_dan_denda_ronda',
        ] as $id => $namaRole) {
            DB::table('role')->insert([
                'id' => $id,
                'nama_role' => $namaRole,
                'created_at' => now(),
                'updated_at' => now(),
            ]);
        }
    }

    public function test_changing_a_warga_role_to_iuran_role_is_persisted(): void
    {
        $ketua = Pengguna::create([
            'role_id' => 1,
            'nama' => 'Ketua',
            'username' => 'ketua',
        ]);
        $budi = Pengguna::create([
            'role_id' => 3,
            'nama' => 'Budi',
            'username' => 'budi',
            'gang' => 'Gang E6',
            'blok' => 'E6/1',
            'status' => 'aktif',
        ]);
        $request = Request::create('/api/ketua-rt/warga/2', 'PUT', [
            'nama' => 'Budi',
            'username' => 'budi',
            'gang' => 'Gang E6',
            'blok' => 'E6/1',
            'jenis_kelamin' => null,
            'no_hp' => null,
            'email' => null,
            'password' => null,
            'role_id' => 4,
        ]);
        $request->setUserResolver(static fn () => $ketua);

        $response = app(KelolaWargaApiController::class)->update($request, $budi);

        $this->assertSame(4, (int) $budi->fresh()->role_id);
        $this->assertSame(
            'warga_pj_iuran_dan_denda_ronda',
            $response->getData(true)['data']['role']['nama_role']
        );
    }
}
