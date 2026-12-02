<?php

namespace Tests\Feature;

use App\Http\Controllers\Api\WargaPJIurandanDendaRonda\IuranApiController;
use App\Http\Middleware\CekRole;
use App\Models\Iuran;
use App\Models\IuranSampahPembayaran;
use App\Models\Kegiatan;
use App\Models\Pengguna;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Tests\TestCase as ApplicationTestCase;

class IuranApiTest extends ApplicationTestCase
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
            $table->string('nama')->nullable();
            $table->string('gang')->nullable();
            $table->string('blok')->nullable();
            $table->string('status')->default('aktif');
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('kegiatan', function (Blueprint $table) {
            $table->id();
            $table->string('nama_kegiatan');
            $table->string('status');
            $table->dateTime('tanggal_mulai')->nullable();
            $table->timestamps();
        });
        Schema::connection('sqlite')->create('iuran', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('kegiatan_id')->nullable()->unique();
            $table->string('kegiatan_custom', 150)->nullable();
            $table->string('jenis_iuran', 20)->default('kegiatan');
            $table->unsignedBigInteger('nominal_per_bulan')->nullable();
            $table->unsignedSmallInteger('tahun')->nullable();
            $table->string('nama_iuran', 150);
            $table->text('deskripsi')->nullable();
            $table->string('tujuan_iuran', 255);
            $table->unsignedBigInteger('total_iuran')->nullable();
            $table->unsignedBigInteger('total_terkumpul')->nullable();
            $table->string('gang', 50);
            $table->timestamps();
        });
        Schema::connection('sqlite')->create(
            'iuran_sampah_pembayaran',
            function (Blueprint $table) {
                $table->id();
                $table->unsignedBigInteger('iuran_id');
                $table->unsignedBigInteger('pengguna_id');
                $table->date('periode');
                $table->dateTime('dibayar_pada')->nullable();
                $table->timestamps();
                $table->unique(
                    ['iuran_id', 'pengguna_id', 'periode'],
                    'iuran_sampah_pembayaran_unique'
                );
            }
        );

        DB::table('role')->insert([
            ['id' => 3, 'nama_role' => 'warga_biasa', 'created_at' => now(), 'updated_at' => now()],
            ['id' => 4, 'nama_role' => 'warga_pj_iuran_dan_denda_ronda', 'created_at' => now(), 'updated_at' => now()],
        ]);
    }

    public function test_readers_only_see_iuran_for_their_gang_and_all_gangs(): void
    {
        $reader = $this->buatPengguna(3, 'warga_biasa', 'Gang E6');
        Iuran::create($this->dataIuran('Iuran E6', 'Gang E6'));
        Iuran::create($this->dataIuran('Iuran E4', 'Gang E4/E5'));
        Iuran::create($this->dataIuran('Iuran umum', 'Semua Gang'));

        $response = app(IuranApiController::class)->index(
            $this->request('GET', [], $reader)
        );

        $namaIuran = array_column($response->getData(true)['data'], 'nama_iuran');
        sort($namaIuran);
        $this->assertSame(['Iuran E6', 'Iuran umum'], $namaIuran);
    }

    public function test_iuran_list_can_search_and_filter_by_creation_month_and_year(): void
    {
        $manager = $this->buatPengguna(
            4,
            'warga_pj_iuran_dan_denda_ronda',
            'Gang E6'
        );
        $matching = Iuran::create($this->dataIuran('Iuran kebersihan', 'Gang E6'));
        $differentName = Iuran::create($this->dataIuran('Iuran keamanan', 'Gang E6'));
        $differentMonth = Iuran::create($this->dataIuran('Iuran kebersihan', 'Gang E6'));
        DB::table('iuran')->where('id', $matching->id)->update([
            'created_at' => '2026-12-01 10:00:00',
        ]);
        DB::table('iuran')->where('id', $differentName->id)->update([
            'created_at' => '2026-12-02 10:00:00',
        ]);
        DB::table('iuran')->where('id', $differentMonth->id)->update([
            'created_at' => '2026-11-30 10:00:00',
        ]);

        $response = app(IuranApiController::class)->index(
            $this->request(
                'GET',
                ['search' => 'kebersihan', 'bulan' => 12, 'tahun' => 2026],
                $manager
            )
        )->getData(true);

        $this->assertSame(1, $response['meta']['total']);
        $this->assertSame('Iuran kebersihan', $response['data'][0]['nama_iuran']);
    }

    public function test_renamed_role_id_keeps_dashboard_route_access_during_migration(): void
    {
        $manager = $this->buatPengguna(
            4,
            'warga_pj_iuran_dan_denda_ronda',
            'Gang E6'
        );
        DB::table('role')
            ->where('id', 4)
            ->update(['nama_role' => 'warga_pj_iuran']);

        foreach ([
            'warga_pj_iuran_dan_denda_ronda',
            'warga_pj_iuran',
        ] as $routeRole) {
            $response = app(CekRole::class)->handle(
                $this->request('GET', [], $manager),
                fn () => response()->json(['berhasil' => true]),
                $routeRole
            );

            $this->assertSame(200, $response->getStatusCode());
        }
    }

    public function test_iuran_cards_are_paid_only_when_the_user_has_paid_all_twelve_months(): void
    {
        $warga = $this->buatPengguna(3, 'warga_biasa', 'Gang E6', 'E6/01');
        $iuran = Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 20000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);
        $controller = app(IuranApiController::class);

        $belumBayar = $controller->index(
            $this->request('GET', [], $warga)
        )->getData(true)['data'][0];
        $this->assertFalse($belumBayar['status_pembayaran_anda']);
        $this->assertCount(12, $belumBayar['status_pembayaran_bulanan_anda']);

        foreach (range(1, 11) as $bulan) {
            IuranSampahPembayaran::create([
                'iuran_id' => $iuran->id,
                'pengguna_id' => $warga->id,
                'periode' => sprintf('2026-%02d-01', $bulan),
                'dibayar_pada' => now(config('app.timezone')),
            ]);
        }

        $belumLunasSemuaBulan = $controller->index(
            $this->request('GET', [], $warga)
        )->getData(true)['data'][0];
        $this->assertFalse($belumLunasSemuaBulan['status_pembayaran_anda']);

        IuranSampahPembayaran::create([
            'iuran_id' => $iuran->id,
            'pengguna_id' => $warga->id,
            'periode' => '2026-12-01',
            'dibayar_pada' => now(config('app.timezone')),
        ]);

        $sudahBayar = $controller->index(
            $this->request('GET', [], $warga)
        )->getData(true)['data'][0];
        $detail = $controller->show(
            $this->request('GET', [], $warga),
            $iuran
        )->getData(true)['data'];

        $this->assertTrue($sudahBayar['status_pembayaran_anda']);
        $this->assertTrue($detail['status_pembayaran_anda']);
    }

    public function test_legacy_trash_card_uses_current_year_and_stays_unpaid_without_monthly_statuses(): void
    {
        $warga = $this->buatPengguna(3, 'warga_biasa', 'Gang E6', 'E6/01');
        Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 20000,
            'nama_iuran' => 'Iuran Sampah Lama',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);

        $data = app(IuranApiController::class)->index(
            $this->request('GET', [], $warga)
        )->getData(true)['data'][0];

        $this->assertSame(now(config('app.timezone'))->year, $data['tahun']);
        $this->assertFalse($data['status_pembayaran_anda']);
        $this->assertCount(12, $data['status_pembayaran_bulanan_anda']);
    }

    public function test_manager_can_link_an_approved_activity_but_not_an_unapproved_one(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $approved = Kegiatan::create([
            'nama_kegiatan' => 'Kerja Bakti',
            'status' => 'disetujui',
        ]);
        $unapproved = Kegiatan::create([
            'nama_kegiatan' => 'Rencana Kegiatan',
            'status' => 'terbit',
        ]);
        $controller = app(IuranApiController::class);

        $response = $controller->store($this->request('POST', [
            'kegiatan_id' => $approved->id,
            'nama_iuran' => 'Iuran Kerja Bakti',
            'tujuan_iuran' => 'Pembelian perlengkapan',
            'total_iuran' => 250000,
            'gang' => 'Gang E6',
        ], $manager));

        $this->assertSame(201, $response->getStatusCode());
        $this->assertDatabaseHas('iuran', [
            'kegiatan_id' => $approved->id,
            'nama_iuran' => 'Iuran Kerja Bakti',
        ]);

        $this->expectException(ValidationException::class);
        $controller->store($this->request('POST', [
            'kegiatan_id' => $unapproved->id,
            'nama_iuran' => 'Iuran belum disetujui',
            'tujuan_iuran' => 'Uji validasi',
            'total_iuran' => 100000,
            'gang' => 'Gang E6',
        ], $manager));
    }

    public function test_manager_can_create_iuran_without_a_total_target(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $response = app(IuranApiController::class)->store($this->request('POST', [
            'nama_iuran' => 'Iuran Tanpa Target',
            'tujuan_iuran' => 'Pengumpulan sukarela',
            'gang' => 'Gang E6',
        ], $manager));

        $this->assertSame(201, $response->getStatusCode());
        $this->assertNull($response->getData(true)['data']['total_iuran']);
    }

    public function test_manager_can_create_monthly_trash_contribution(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $response = app(IuranApiController::class)->store($this->request('POST', [
            'jenis_iuran' => 'sampah',
            'nama_iuran' => 'Iuran Sampah',
            'tujuan_iuran' => 'Pengelolaan sampah lingkungan',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'gang' => 'Gang E6',
        ], $manager));

        $this->assertSame(201, $response->getStatusCode());
        $this->assertDatabaseHas('iuran', [
            'nama_iuran' => 'Iuran Sampah',
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'kegiatan_id' => null,
        ]);
    }

    public function test_manager_must_select_a_year_for_a_trash_contribution(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->store($this->request('POST', [
            'jenis_iuran' => 'sampah',
            'nama_iuran' => 'Iuran Sampah',
            'tujuan_iuran' => 'Pengelolaan sampah lingkungan',
            'nominal_per_bulan' => 25000,
            'gang' => 'Gang E6',
        ], $manager));
    }

    public function test_trash_actual_cannot_be_entered_as_a_manual_total(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $iuran = Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);

        $this->expectException(HttpException::class);
        app(IuranApiController::class)->simpanAktual(
            $this->request('PATCH', ['total_terkumpul' => 50000], $manager),
            $iuran
        );
    }

    public function test_legacy_monthly_iuran_uses_the_block_payment_checklist(): void
    {
        $manager = $this->buatPengguna(
            4,
            'warga_pj_iuran_dan_denda_ronda',
            'Gang C16/E1',
            'C16/1'
        );
        $iuran = Iuran::create([
            'jenis_iuran' => 'kegiatan',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah Lama',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);
        $controller = app(IuranApiController::class);
        $response = $controller->pembayaranSampah(
            $this->request('GET', [], $manager),
            $iuran
        );

        $this->assertSame(200, $response->getStatusCode());

        $this->expectException(HttpException::class);
        $controller->simpanAktual(
            $this->request('PATCH', ['total_terkumpul' => 50000], $manager),
            $iuran
        );
    }

    public function test_trash_payment_list_is_grouped_by_block_within_gang_scope(): void
    {
        $manager = $this->buatPengguna(
            4,
            'warga_pj_iuran_dan_denda_ronda',
            'Gang C16/E1',
            'C16/1'
        );
        $this->buatPengguna(3, 'warga_biasa', 'Gang E6', 'E6/01');
        $this->buatPengguna(3, 'warga_biasa', 'Gang E6', 'E6/02');
        $wargaDiGangLain = $this->buatPengguna(
            3,
            'warga_biasa',
            'Gang E2/E3',
            'E2/01'
        );
        $iuran = Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);

        $data = app(IuranApiController::class)
            ->pembayaranSampah(
                $this->request('GET', [], $manager),
                $iuran
            )
            ->getData(true)['data'];

        $this->assertSame(2, $data['jumlah_warga']);
        $this->assertCount(2, $data['blok']);
        $this->assertSame(
            ['E6/01', 'E6/02'],
            array_column($data['blok'], 'blok')
        );

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->ubahPembayaranSampah(
            $this->request('PATCH', [
                'pengguna_id' => $wargaDiGangLain->id,
                'periode' => '2026-12',
                'dibayar' => true,
            ], $manager),
            $iuran
        );
    }

    public function test_iuran_manager_can_mark_their_own_monthly_payment(): void
    {
        $manager = $this->buatPengguna(
            4,
            'warga_pj_iuran_dan_denda_ronda',
            'Gang E6',
            'E6/01'
        );
        $iuran = Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);
        $controller = app(IuranApiController::class);

        $data = $controller->pembayaranSampah(
            $this->request('GET', [], $manager),
            $iuran
        )->getData(true)['data'];
        $wargaIds = collect($data['blok'])
            ->flatMap(fn (array $blok) => $blok['warga'])
            ->pluck('id')
            ->all();

        $this->assertContains((int) $manager->id, $wargaIds);

        $response = $controller->ubahPembayaranSampah(
            $this->request('PATCH', [
                'pengguna_id' => $manager->id,
                'periode' => '2026-01',
                'dibayar' => true,
            ], $manager),
            $iuran
        );

        $this->assertTrue($response->getData(true)['data']['sudah_bayar']);
    }

    public function test_trash_payments_are_counted_separately_per_month(): void
    {
        $manager = $this->buatPengguna(
            4,
            'warga_pj_iuran_dan_denda_ronda',
            'Gang C16/E1',
            'C16/1'
        );
        $warga = $this->buatPengguna(3, 'warga_biasa', 'Gang E6', 'E6/01');
        $iuran = Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);
        $controller = app(IuranApiController::class);

        $dibayar = $controller->ubahPembayaranSampah(
            $this->request('PATCH', [
                'pengguna_id' => $warga->id,
                'periode' => '2026-12',
                'dibayar' => true,
            ], $manager),
            $iuran
        );
        $this->assertTrue($dibayar->getData(true)['data']['sudah_bayar']);
        $this->assertNotNull($dibayar->getData(true)['data']['dibayar_pada']);

        $tahunan = $controller->pembayaranSampah(
            $this->request('GET', [], $manager),
            $iuran
        )->getData(true)['data'];

        $this->assertSame(2026, $tahunan['tahun']);
        $this->assertCount(12, $tahunan['bulan']);
        $this->assertSame(1, $tahunan['bulan'][11]['jumlah_lunas']);
        $this->assertSame(25000, $tahunan['bulan'][11]['total_terkumpul']);
        $this->assertSame(0, $tahunan['bulan'][0]['jumlah_lunas']);
        $this->assertSame(25000, $tahunan['total_terkumpul']);
        $this->assertSame(
            '2026-12',
            $tahunan['blok'][0]['warga'][0]['status_bulanan'][11]['periode']
        );

        $controller->ubahPembayaranSampah(
            $this->request('PATCH', [
                'pengguna_id' => $warga->id,
                'periode' => '2026-12',
                'dibayar' => false,
            ], $manager),
            $iuran
        );
        $catatan = DB::table('iuran_sampah_pembayaran')
            ->where('iuran_id', $iuran->id)
            ->where('pengguna_id', $warga->id)
            ->first();
        $this->assertNotNull($catatan);
        $this->assertNull($catatan->dibayar_pada);
    }

    public function test_trash_payment_cannot_be_recorded_for_a_month_outside_the_card_year(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang C16/E1');
        $warga = $this->buatPengguna(3, 'warga_biasa', 'Gang E6', 'E6/01');
        $iuran = Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah 2026',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->ubahPembayaranSampah(
            $this->request('PATCH', [
                'pengguna_id' => $warga->id,
                'periode' => '2027-01',
                'dibayar' => true,
            ], $manager),
            $iuran
        );
    }

    public function test_trash_card_year_cannot_change_after_a_payment_is_recorded(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang C16/E1');
        $warga = $this->buatPengguna(3, 'warga_biasa', 'Gang E6', 'E6/01');
        $iuran = Iuran::create([
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'tahun' => 2026,
            'nama_iuran' => 'Iuran Sampah 2026',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ]);
        IuranSampahPembayaran::create([
            'iuran_id' => $iuran->id,
            'pengguna_id' => $warga->id,
            'periode' => '2026-01-01',
            'dibayar_pada' => now(config('app.timezone')),
        ]);

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->update($this->request('PUT', [
            'jenis_iuran' => 'sampah',
            'nominal_per_bulan' => 25000,
            'tahun' => 2027,
            'nama_iuran' => 'Iuran Sampah 2027',
            'tujuan_iuran' => 'Pengelolaan sampah',
            'gang' => 'Gang E6',
        ], $manager), $iuran);
    }

    public function test_manager_can_create_iuran_with_a_custom_activity_name(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $response = app(IuranApiController::class)->store($this->request('POST', [
            'nama_iuran' => 'Iuran Kegiatan Khusus',
            'tujuan_iuran' => 'Pembelian perlengkapan',
            'gang' => 'Gang E6',
            'kegiatan_id' => null,
            'kegiatan_custom_mode' => true,
            'kegiatan_custom' => 'Renovasi Pos Ronda',
        ], $manager));

        $this->assertSame(201, $response->getStatusCode());
        $this->assertNull($response->getData(true)['data']['kegiatan_id']);
        $this->assertSame(
            'Renovasi Pos Ronda',
            $response->getData(true)['data']['kegiatan_custom']
        );
    }

    public function test_manager_can_update_the_actual_collected_amount(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $iuran = Iuran::create($this->dataIuran('Iuran Kerja Bakti', 'Gang E6'));
        $controller = app(IuranApiController::class);

        $initialResponse = $controller->simpanAktual(
            $this->request('PATCH', ['total_terkumpul' => 100000], $manager),
            $iuran
        );
        $this->assertSame(200, $initialResponse->getStatusCode());

        $response = $controller->update(
            $this->request('PUT', [
                ...$this->dataIuran('Iuran Kerja Bakti', 'Gang E6'),
                'total_terkumpul' => 175000,
                'kegiatan_id' => null,
                'kegiatan_custom' => null,
            ], $manager),
            $iuran
        );

        $this->assertSame(200, $response->getStatusCode());
        $this->assertDatabaseHas('iuran', [
            'id' => $iuran->id,
            'total_terkumpul' => 175000,
        ]);
    }

    public function test_actual_amount_cannot_be_initialized_from_the_edit_endpoint(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $iuran = Iuran::create($this->dataIuran('Iuran Kerja Bakti', 'Gang E6'));

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->update(
            $this->request('PUT', [
                ...$this->dataIuran('Iuran Kerja Bakti', 'Gang E6'),
                'total_terkumpul' => 175000,
            ], $manager),
            $iuran
        );
    }

    public function test_read_only_role_cannot_update_the_actual_collected_amount(): void
    {
        $reader = $this->buatPengguna(3, 'warga_biasa', 'Gang E6');
        $iuran = Iuran::create($this->dataIuran('Iuran Kerja Bakti', 'Gang E6'));

        $this->expectException(HttpException::class);
        app(IuranApiController::class)->simpanAktual(
            $this->request('PATCH', ['total_terkumpul' => 175000], $reader),
            $iuran
        );
    }

    public function test_custom_activity_requires_a_name_when_selected(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->store($this->request('POST', [
            ...$this->dataIuran('Iuran Kegiatan Khusus', 'Gang E6'),
            'kegiatan_custom_mode' => true,
            'kegiatan_custom' => null,
        ], $manager));
    }

    public function test_custom_activity_cannot_be_combined_with_an_approved_activity(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $approved = Kegiatan::create([
            'nama_kegiatan' => 'Kerja Bakti',
            'status' => 'disetujui',
        ]);

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->store($this->request('POST', [
            ...$this->dataIuran('Iuran Kerja Bakti', 'Gang E6'),
            'kegiatan_id' => $approved->id,
            'kegiatan_custom_mode' => true,
            'kegiatan_custom' => 'Kegiatan Lain',
        ], $manager));
    }

    public function test_total_iuran_must_be_positive_when_provided(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');

        $this->expectException(ValidationException::class);
        app(IuranApiController::class)->store($this->request('POST', [
            ...$this->dataIuran('Iuran Tidak Valid', 'Gang E6'),
            'total_iuran' => 0,
        ], $manager));
    }

    public function test_read_only_role_cannot_create_iuran(): void
    {
        $reader = $this->buatPengguna(3, 'warga_biasa', 'Gang E6');

        $this->expectException(HttpException::class);
        app(IuranApiController::class)->store($this->request('POST', [], $reader));
    }

    public function test_manager_can_edit_an_iuran_after_its_activity_is_no_longer_approved(): void
    {
        $manager = $this->buatPengguna(4, 'warga_pj_iuran_dan_denda_ronda', 'Gang E6');
        $kegiatan = Kegiatan::create([
            'nama_kegiatan' => 'Kerja Bakti',
            'status' => 'disetujui',
        ]);
        $iuran = Iuran::create([
            ...$this->dataIuran('Iuran Kerja Bakti', 'Gang E6'),
            'kegiatan_id' => $kegiatan->id,
        ]);
        $kegiatan->update(['status' => 'terbit']);

        $response = app(IuranApiController::class)->update(
            $this->request('PUT', [
                ...$this->dataIuran('Iuran Kerja Bakti Diperbarui', 'Gang E6'),
                'kegiatan_id' => $kegiatan->id,
            ], $manager),
            $iuran
        );

        $this->assertSame(200, $response->getStatusCode());
        $this->assertDatabaseHas('iuran', [
            'id' => $iuran->id,
            'nama_iuran' => 'Iuran Kerja Bakti Diperbarui',
            'kegiatan_id' => $kegiatan->id,
        ]);
    }

    public function test_iuran_options_route_is_not_captured_as_an_iuran_id(): void
    {
        $route = app('router')->getRoutes()->match(
            Request::create('/api/warga-pj-iuran/iuran/opsi', 'GET')
        );

        $this->assertSame(
            IuranApiController::class.'@opsi',
            $route->getActionName()
        );
    }

    private function buatPengguna(
        int $id,
        string $role,
        string $gang,
        ?string $blok = null
    ): Pengguna {
        return Pengguna::create([
            'role_id' => $id,
            'nama' => $role,
            'gang' => $gang,
            'blok' => $blok,
            'status' => 'aktif',
        ]);
    }

    private function dataIuran(string $nama, string $gang): array
    {
        return [
            'nama_iuran' => $nama,
            'tujuan_iuran' => 'Tujuan pengujian',
            'total_iuran' => 100000,
            'gang' => $gang,
        ];
    }

    private function request(string $method, array $data, Pengguna $pengguna): Request
    {
        $request = Request::create('/api/iuran', $method, $data);
        $request->setUserResolver(static fn () => $pengguna);

        return $request;
    }
}
