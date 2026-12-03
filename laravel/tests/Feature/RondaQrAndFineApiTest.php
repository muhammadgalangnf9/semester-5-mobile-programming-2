<?php

namespace Tests\Feature;

use App\Http\Controllers\Api\WargaBiasa\JadwalRondaApiController as WargaJadwalRondaApiController;
use App\Http\Controllers\Api\WargaPJIurandanDendaRonda\DendaRondaApiController;
use App\Http\Controllers\Api\WargaPJIurandanDendaRonda\RondaKehadiranApiController;
use App\Http\Controllers\Api\WargaPJIurandanDendaRonda\RondaQrApiController;
use App\Http\Controllers\Api\WargaPJKegiatandanJadwalRonda\JadwalRondaApiController as WargaPJJadwalRondaApiController;
use App\Models\DendaRonda;
use App\Models\JadwalRonda;
use App\Models\KehadiranRonda;
use App\Models\Pengguna;
use Carbon\Carbon;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Tests\TestCase as ApplicationTestCase;

class RondaQrAndFineApiTest extends ApplicationTestCase
{
    protected function setUp(): void
    {
        parent::setUp();

        config([
            'database.default' => 'sqlite',
            'database.connections.sqlite.database' => ':memory:',
            'app.timezone' => 'Asia/Jakarta',
            'app.key' => 'test-key-for-ronda-qr',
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
            $table->string('nama')->nullable();
            $table->string('gang')->nullable();
            $table->string('blok')->nullable();
            $table->string('status')->default('aktif');
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('jadwal_ronda', function (Blueprint $table) {
            $table->id();
            $table->json('hari');
            $table->json('peserta');
            $table->string('waktu_mulai');
            $table->string('waktu_selesai');
            $table->string('gang');
            $table->string('status')->default('aktif');
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('kehadiran_ronda', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('jadwal_ronda_id');
            $table->unsignedBigInteger('pengguna_id');
            $table->date('tanggal');
            $table->dateTime('waktu_scan');
            $table->timestamps();
            $table->unique(
                ['jadwal_ronda_id', 'pengguna_id', 'tanggal'],
                'kehadiran_ronda_peserta_tanggal_unique'
            );
        });
        foreach ([
            '2026_12_02_000003_create_denda_ronda_table.php',
            '2026_12_02_000004_create_pengaturan_denda_ronda_table.php',
            '2026_12_02_000005_make_denda_ronda_creator_nullable.php',
            '2026_12_02_000006_create_denda_ronda_diproses_table.php',
        ] as $migration) {
            $migration = require base_path("database/migrations/{$migration}");
            $migration->up();
        }

        DB::table('role')->insert([
            ['id' => 1, 'nama_role' => 'ketua_rt', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 2, 'nama_role' => 'warga_pj_kegiatan_dan_jadwal_ronda', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 3, 'nama_role' => 'warga_biasa', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 4, 'nama_role' => 'warga_pj_iuran_dan_denda_ronda', 'created_at' => now(), 'updated_at' => now()],
        ]);
        Carbon::setTestNow(Carbon::parse('2026-12-07 20:00:00', 'Asia/Jakarta'));
    }

    protected function tearDown(): void
    {
        Carbon::setTestNow();
        parent::tearDown();
    }

    public function test_qr_scan_records_registered_participant_once_per_schedule_date(): void
    {
        $manager = $this->buatPengguna(2, 'Pengelola Ronda');
        $peserta = $this->buatPengguna(3, 'Warga');
        $jadwal = $this->buatJadwal([$peserta->id]);
        $controller = app(RondaQrApiController::class);
        $daftarJadwal = app(WargaJadwalRondaApiController::class);
        $sebelumScan = $daftarJadwal
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];
        $this->assertSame('belum_hadir', $sebelumScan);

        $qr = $controller->token($this->request([], $manager), $jadwal)
            ->getData(true)['data']['token'];

        $response = $controller->scan(
            $this->request(['token' => $qr], $peserta)
        );
        $this->assertSame(200, $response->getStatusCode());
        $this->assertTrue(
            DB::table('kehadiran_ronda')
                ->where('jadwal_ronda_id', $jadwal->id)
                ->where('pengguna_id', $peserta->id)
                ->whereDate('tanggal', '2026-12-07')
                ->exists()
        );
        $sesudahScan = $daftarJadwal
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];
        $this->assertSame('hadir', $sesudahScan);

        $duplicate = $controller->scan(
            $this->request(['token' => $qr], $peserta)
        );
        $this->assertSame(409, $duplicate->getStatusCode());
    }

    public function test_fine_list_can_filter_by_name_month_and_year(): void
    {
        $manager = $this->buatPengguna(4, 'Pengelola Denda');
        $matching = $this->buatPengguna(3, 'Siti Rahma');
        $differentMonth = $this->buatPengguna(3, 'Siti Lestari');
        $differentName = $this->buatPengguna(3, 'Budi Santoso');
        $jadwal = $this->buatJadwal([
            $matching->id,
            $differentMonth->id,
            $differentName->id,
        ]);
        foreach ([
            [$matching, '2026-12-07'],
            [$differentMonth, '2026-11-30'],
            [$differentName, '2026-12-06'],
        ] as [$pengguna, $tanggal]) {
            DendaRonda::create([
                'jadwal_ronda_id' => $jadwal->id,
                'pengguna_id' => $pengguna->id,
                'dibuat_oleh' => $manager->id,
                'tanggal_denda' => $tanggal,
                'nominal' => 15000,
                'status' => 'belum_bayar',
            ]);
        }

        $response = app(DendaRondaApiController::class)
            ->index($this->request([
                'nama' => 'Siti',
                'bulan' => 12,
                'tahun' => 2026,
            ], $manager))
            ->getData(true);

        $this->assertSame(1, $response['meta']['total']);
        $this->assertSame('Siti Rahma', $response['data'][0]['pengguna']['nama']);
    }

    public function test_read_only_roles_see_own_fines_and_ketua_rt_sees_all(): void
    {
        $manager = $this->buatPengguna(4, 'Pengelola Denda');
        $warga = $this->buatPengguna(3, 'Warga');
        $pjRonda = $this->buatPengguna(2, 'PJ Ronda');
        $jadwal = $this->buatJadwal([$warga->id, $pjRonda->id]);

        DendaRonda::create([
            'jadwal_ronda_id' => $jadwal->id,
            'pengguna_id' => $warga->id,
            'dibuat_oleh' => $manager->id,
            'tanggal_denda' => '2026-12-07',
            'nominal' => 15000,
            'status' => 'sudah_bayar',
            'dibayar_pada' => '2026-12-07 19:00:00',
        ]);
        DendaRonda::create([
            'jadwal_ronda_id' => $jadwal->id,
            'pengguna_id' => $pjRonda->id,
            'dibuat_oleh' => $manager->id,
            'tanggal_denda' => '2026-12-07',
            'nominal' => 15000,
            'status' => 'belum_bayar',
        ]);

        $controller = app(DendaRondaApiController::class);
        $dendaWarga = $controller
            ->index($this->request([], $warga))
            ->getData(true)['data'];
        $dendaPj = $controller
            ->index($this->request([], $pjRonda))
            ->getData(true)['data'];
        $dendaKetuaRt = $controller
            ->index($this->request([], $this->buatPengguna(1, 'Ketua RT')))
            ->getData(true)['data'];

        $this->assertCount(1, $dendaWarga);
        $this->assertSame('sudah_bayar', $dendaWarga[0]['status']);
        $this->assertCount(1, $dendaPj);
        $this->assertSame('belum_bayar', $dendaPj[0]['status']);
        $this->assertCount(2, $dendaKetuaRt);
    }

    public function test_schedule_list_hides_attendance_badge_when_not_assigned_today(): void
    {
        $peserta = $this->buatPengguna(3, 'Warga');
        $jadwalHariIni = $this->buatJadwal([$peserta->id]);
        $jadwalHariIni->update(['hari' => ['Senin']]);
        $jadwalHariLain = $this->buatJadwal([$peserta->id]);
        $jadwalHariLain->update(['hari' => ['Selasa']]);
        $jadwalBukanGiliran = $this->buatJadwal([]);

        $response = app(WargaJadwalRondaApiController::class)
            ->index($this->request([], $peserta))
            ->getData(true);
        $jadwal = collect($response['data'])->keyBy('id');

        $this->assertSame(
            'belum_hadir',
            $jadwal[$jadwalHariIni->id]['status_kehadiran_anda']
        );
        $this->assertNull(
            $jadwal[$jadwalHariLain->id]['status_kehadiran_anda']
        );
        $this->assertNull(
            $jadwal[$jadwalBukanGiliran->id]['status_kehadiran_anda']
        );
    }

    public function test_manager_schedule_list_includes_gangs_used_by_schedules_as_filter_options(): void
    {
        $manager = $this->buatPengguna(2, 'Pengelola Ronda');
        $peserta = $this->buatPengguna(3, 'Warga E4');
        $peserta->update(['gang' => 'Gang E4/E5']);
        $jadwal = $this->buatJadwal([$peserta->id]);
        $jadwal->update(['gang' => 'Gang E6']);

        $response = app(WargaPJJadwalRondaApiController::class)
            ->index($this->request([], $manager))
            ->getData(true);

        $this->assertContains('Gang E6', $response['opsi_gang']);
    }

    public function test_iuran_and_fine_manager_is_available_as_a_ronda_participant(): void
    {
        $this->buatPengguna(4, 'Budi');

        $response = app(WargaPJJadwalRondaApiController::class)
            ->daftarPeserta()
            ->getData(true);

        $this->assertContains('Budi', array_column($response['data'], 'nama'));
    }

    public function test_schedule_badge_changes_to_absent_after_the_end_time(): void
    {
        $peserta = $this->buatPengguna(3, 'Warga');
        $jadwal = $this->buatJadwal([$peserta->id]);
        $daftarJadwal = app(WargaJadwalRondaApiController::class);

        Carbon::setTestNow(Carbon::parse('2026-12-07 21:59:59', 'Asia/Jakarta'));
        $statusSebelumJadwalSelesai = $daftarJadwal
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];
        $this->assertSame('belum_hadir', $statusSebelumJadwalSelesai);

        Carbon::setTestNow(Carbon::parse('2026-12-07 22:00:00', 'Asia/Jakarta'));
        $statusSesudahJadwal = $daftarJadwal
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];
        $this->assertSame('tidak_hadir', $statusSesudahJadwal);

        $this->buatKehadiran($jadwal, $peserta, '2026-12-07', '21:00:00');
        $statusSetelahKehadiranTercatat = $daftarJadwal
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];
        $this->assertSame('hadir', $statusSetelahKehadiranTercatat);
    }

    public function test_overnight_schedule_badge_uses_the_shift_start_date(): void
    {
        $peserta = $this->buatPengguna(3, 'Warga');
        $jadwal = $this->buatJadwal([$peserta->id]);
        $jadwal->update([
            'hari' => ['Minggu'],
            'waktu_mulai' => '22:00',
            'waktu_selesai' => '02:00',
        ]);
        Carbon::setTestNow(Carbon::parse('2026-12-07 01:00:00', 'Asia/Jakarta'));

        $daftarJadwal = app(WargaJadwalRondaApiController::class);
        $sebelumScan = $daftarJadwal
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];
        $this->assertSame('belum_hadir', $sebelumScan);

        DB::table('kehadiran_ronda')->insert([
            'jadwal_ronda_id' => $jadwal->id,
            'pengguna_id' => $peserta->id,
            'tanggal' => '2026-12-06',
            'waktu_scan' => '2026-12-07 00:45:00',
            'created_at' => now(),
            'updated_at' => now(),
        ]);
        $sesudahScan = $daftarJadwal
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];
        $this->assertSame('hadir', $sesudahScan);
    }

    public function test_overnight_schedule_shows_absent_after_its_end_time(): void
    {
        $peserta = $this->buatPengguna(3, 'Warga');
        $jadwal = $this->buatJadwal([$peserta->id]);
        $jadwal->update([
            'hari' => ['Minggu'],
            'waktu_mulai' => '22:00',
            'waktu_selesai' => '02:00',
        ]);
        Carbon::setTestNow(Carbon::parse('2026-12-07 02:01:00', 'Asia/Jakarta'));

        $status = app(WargaJadwalRondaApiController::class)
            ->index($this->request([], $peserta))
            ->getData(true)['data'][0]['status_kehadiran_anda'];

        $this->assertSame('tidak_hadir', $status);
    }

    public function test_attendance_history_is_private_and_managers_can_view_all_participants(): void
    {
        $manager = $this->buatPengguna(2, 'Pengelola Ronda');
        $peserta = $this->buatPengguna(3, 'Peserta');
        $pesertaLain = $this->buatPengguna(3, 'Peserta Lain');
        $jadwal = $this->buatJadwal([$peserta->id, $pesertaLain->id]);
        $this->buatKehadiran($jadwal, $peserta, '2026-12-01', '20:00:00');
        $this->buatKehadiran($jadwal, $pesertaLain, '2026-12-02', '20:30:00');

        $controller = app(RondaKehadiranApiController::class);
        $riwayatPribadi = $controller
            ->pribadi($this->request([], $peserta))
            ->getData(true);
        $this->assertCount(1, $riwayatPribadi['data']);
        $this->assertSame('2026-12-01', $riwayatPribadi['data'][0]['tanggal']);
        $this->assertArrayNotHasKey('pengguna', $riwayatPribadi['data'][0]);

        $riwayatPeserta = $controller
            ->peserta($this->request([], $manager))
            ->getData(true);
        $this->assertCount(2, $riwayatPeserta['data']);
        $this->assertSame(
            'Peserta Lain',
            $riwayatPeserta['data'][0]['pengguna']['nama']
        );
    }

    public function test_non_managers_cannot_view_other_participants_attendance_history(): void
    {
        $warga = $this->buatPengguna(3, 'Warga');

        $this->expectException(HttpException::class);
        app(RondaKehadiranApiController::class)
            ->peserta($this->request([], $warga));
    }

    public function test_qr_scan_rejects_an_account_not_assigned_to_the_schedule(): void
    {
        $manager = $this->buatPengguna(2, 'Pengelola Ronda');
        $pesertaTerdaftar = $this->buatPengguna(3, 'Peserta');
        $wargaLain = $this->buatPengguna(3, 'Warga Lain');
        $jadwal = $this->buatJadwal([$pesertaTerdaftar->id]);
        $controller = app(RondaQrApiController::class);
        $qr = $controller->token($this->request([], $manager), $jadwal)
            ->getData(true)['data']['token'];

        $this->expectException(ValidationException::class);
        $controller->scan($this->request(['token' => $qr], $wargaLain));
    }

    public function test_qr_scan_rejects_an_expired_token(): void
    {
        $manager = $this->buatPengguna(2, 'Pengelola Ronda');
        $peserta = $this->buatPengguna(3, 'Peserta');
        $jadwal = $this->buatJadwal([$peserta->id]);
        $controller = app(RondaQrApiController::class);
        $qr = $controller->token($this->request([], $manager), $jadwal)
            ->getData(true)['data']['token'];
        Carbon::setTestNow(now()->addSeconds(61));

        $this->expectException(ValidationException::class);
        $controller->scan($this->request(['token' => $qr], $peserta));
    }

    public function test_global_custom_nominal_generates_fines_for_absent_users_and_marks_paid(): void
    {
        $manager = $this->buatPengguna(4, 'PJ Iuran');
        $peserta = $this->buatPengguna(3, 'Peserta');
        $pesertaHadir = $this->buatPengguna(3, 'Peserta Hadir');
        $jadwal = $this->buatJadwal([$peserta->id, $pesertaHadir->id]);
        $controller = app(DendaRondaApiController::class);

        $response = $controller->simpanNominal($this->request([
            'nominal' => 15000,
        ], $manager));
        $this->assertSame(200, $response->getStatusCode());
        $this->assertSame(15000, $response->getData(true)['data']['nominal']);
        $nominalTersimpan = $controller
            ->nominal($this->request([], $manager))
            ->getData(true)['data']['nominal'];
        $this->assertSame(15000, $nominalTersimpan);

        $this->buatKehadiran(
            $jadwal,
            $pesertaHadir,
            '2026-12-07',
            '21:30:00'
        );
        Carbon::setTestNow(Carbon::parse('2026-12-07 22:01:00', 'Asia/Jakarta'));
        $this->artisan('denda-ronda:generate')->assertExitCode(0);

        $denda = DendaRonda::firstOrFail();
        $this->assertSame($peserta->id, $denda->pengguna_id);
        $this->assertSame('2026-12-07', $denda->tanggal_denda->toDateString());
        $this->assertSame(15000, $denda->nominal);
        $this->assertSame('belum_bayar', $denda->status);
        $this->assertNull($denda->dibuat_oleh);

        $this->artisan('denda-ronda:generate')->assertExitCode(0);
        $this->assertSame(1, DendaRonda::count());

        $paid = $controller->tandaiSudahBayar(
            $this->request([], $manager),
            $denda
        );
        $this->assertSame(200, $paid->getStatusCode());
        $this->assertNotNull($paid->getData(true)['data']['dibayar_pada']);
        $this->assertSame(
            '2026-12-07 22:01:00',
            $denda->refresh()->dibayar_pada->toDateTimeString()
        );
        $this->assertDatabaseHas('denda_ronda', [
            'id' => $denda->id,
            'status' => 'sudah_bayar',
        ]);
    }

    public function test_global_nominal_is_saved_when_settings_row_is_missing(): void
    {
        $manager = $this->buatPengguna(4, 'PJ Iuran');
        $controller = app(DendaRondaApiController::class);

        DB::table('pengaturan_denda_ronda')->where('id', 1)->delete();

        $response = $controller->simpanNominal(
            $this->request(['nominal' => 12500], $manager)
        );

        $this->assertSame(200, $response->getStatusCode());
        $this->assertSame(
            12500,
            $response->getData(true)['data']['nominal']
        );
        $this->assertSame(
            12500,
            $controller
                ->nominal($this->request([], $manager))
                ->getData(true)['data']['nominal']
        );
        $this->assertDatabaseHas('pengaturan_denda_ronda', [
            'id' => 1,
            'nominal' => 12500,
        ]);
    }

    public function test_saving_nominal_after_schedule_end_succeeds_before_scheduler_generates_fine(): void
    {
        $manager = $this->buatPengguna(4, 'PJ Iuran');
        $peserta = $this->buatPengguna(3, 'Peserta');
        $this->buatJadwal([$peserta->id]);
        $controller = app(DendaRondaApiController::class);

        Carbon::setTestNow(Carbon::parse('2026-12-07 22:02:00', 'Asia/Jakarta'));

        $response = $controller->simpanNominal(
            $this->request(['nominal' => 12500], $manager)
        );

        $this->assertSame(200, $response->getStatusCode());
        $this->assertSame(
            12500,
            $response->getData(true)['data']['nominal']
        );
        $this->assertSame(0, DendaRonda::count());

        $this->artisan('denda-ronda:generate')->assertExitCode(0);

        $denda = DendaRonda::firstOrFail();
        $this->assertSame($peserta->id, $denda->pengguna_id);
        $this->assertSame('2026-12-07', $denda->tanggal_denda->toDateString());
        $this->assertSame(12500, $denda->nominal);
        $this->assertSame('belum_bayar', $denda->status);
    }

    public function test_automatic_fine_is_created_only_after_the_schedule_ends(): void
    {
        $peserta = $this->buatPengguna(3, 'Peserta');
        $this->buatJadwal([$peserta->id]);
        DB::table('pengaturan_denda_ronda')->where('id', 1)->update([
            'nominal' => 10000,
            'berlaku_sejak' => '2026-12-07 18:00:00',
        ]);

        Carbon::setTestNow(Carbon::parse('2026-12-07 21:59:00', 'Asia/Jakarta'));
        $this->artisan('denda-ronda:generate')->assertExitCode(0);
        $this->assertSame(0, DendaRonda::count());

        Carbon::setTestNow(Carbon::parse('2026-12-07 22:01:00', 'Asia/Jakarta'));
        $this->artisan('denda-ronda:generate')->assertExitCode(0);
        $this->assertSame(1, DendaRonda::count());
    }

    public function test_overnight_fine_waits_until_the_shift_has_ended(): void
    {
        $peserta = $this->buatPengguna(3, 'Peserta');
        $jadwal = $this->buatJadwal([$peserta->id]);
        $jadwal->update([
            'hari' => ['Minggu'],
            'waktu_mulai' => '22:00',
            'waktu_selesai' => '02:00',
        ]);
        DB::table('pengaturan_denda_ronda')->where('id', 1)->update([
            'nominal' => 10000,
            'berlaku_sejak' => '2026-12-06 18:00:00',
        ]);

        Carbon::setTestNow(Carbon::parse('2026-12-07 01:59:00', 'Asia/Jakarta'));
        $this->artisan('denda-ronda:generate')->assertExitCode(0);
        $this->assertSame(0, DendaRonda::count());

        Carbon::setTestNow(Carbon::parse('2026-12-07 02:01:00', 'Asia/Jakarta'));
        $this->artisan('denda-ronda:generate')->assertExitCode(0);
        $denda = DendaRonda::firstOrFail();
        $this->assertSame($jadwal->id, $denda->jadwal_ronda_id);
        $this->assertSame($peserta->id, $denda->pengguna_id);
        $this->assertSame('2026-12-06', $denda->tanggal_denda->toDateString());
        $this->assertSame(10000, $denda->nominal);
    }

    private function buatPengguna(int $roleId, string $nama): Pengguna
    {
        return Pengguna::create([
            'role_id' => $roleId,
            'nama' => $nama,
            'gang' => 'Gang E6',
            'status' => 'aktif',
        ]);
    }

    private function buatJadwal(array $peserta): JadwalRonda
    {
        return JadwalRonda::create([
            'hari' => ['Senin'],
            'peserta' => $peserta,
            'waktu_mulai' => '19:00',
            'waktu_selesai' => '22:00',
            'gang' => 'Gang E6',
            'status' => 'aktif',
        ]);
    }

    private function buatKehadiran(
        JadwalRonda $jadwal,
        Pengguna $pengguna,
        string $tanggal,
        string $waktuScan
    ): KehadiranRonda {
        return KehadiranRonda::create([
            'jadwal_ronda_id' => $jadwal->id,
            'pengguna_id' => $pengguna->id,
            'tanggal' => $tanggal,
            'waktu_scan' => "{$tanggal} {$waktuScan}",
        ]);
    }

    private function request(array $data, Pengguna $pengguna): Request
    {
        $request = Request::create('/api/ronda', 'POST', $data);
        $request->setUserResolver(static fn () => $pengguna);

        return $request;
    }
}
