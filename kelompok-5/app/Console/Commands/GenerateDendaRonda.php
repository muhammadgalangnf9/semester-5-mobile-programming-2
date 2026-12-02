<?php

namespace App\Console\Commands;

use App\Models\DendaRonda;
use App\Models\JadwalRonda;
use App\Models\KehadiranRonda;
use App\Models\PengaturanDendaRonda;
use App\Models\Pengguna;
use App\Support\RondaScheduleClock;
use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

class GenerateDendaRonda extends Command
{
    protected $signature = 'denda-ronda:generate';

    protected $description = 'Buat denda otomatis untuk peserta ronda yang tidak hadir';

    public function handle(): int
    {
        $pengaturan = PengaturanDendaRonda::query()->find(1);
        if (
            $pengaturan === null
            || $pengaturan->nominal === null
            || $pengaturan->berlaku_sejak === null
        ) {
            $this->warn('Nominal global denda ronda belum diatur.');

            return self::SUCCESS;
        }

        $sekarang = now(config('app.timezone'));
        $tanggalAkhir = $sekarang->copy()->startOfDay();
        $totalDenda = 0;

        JadwalRonda::query()
            ->where('status', 'aktif')
            ->get()
            ->each(function (JadwalRonda $jadwal) use (
                $pengaturan,
                $tanggalAkhir,
                $sekarang,
                &$totalDenda
            ) {
                $tanggalTerakhirDiproses = DB::table('denda_ronda_diproses')
                    ->where('jadwal_ronda_id', $jadwal->id)
                    ->value('tanggal_jadwal');
                $tanggalMulai = $tanggalTerakhirDiproses === null
                    ? $pengaturan->berlaku_sejak->copy()->startOfDay()
                    : Carbon::parse(
                        $tanggalTerakhirDiproses,
                        config('app.timezone')
                    )->addDay()->startOfDay();
                if ($tanggalMulai->gt($tanggalAkhir)) {
                    return;
                }

                for (
                    $tanggal = $tanggalMulai->copy();
                    $tanggal->lte($tanggalAkhir);
                    $tanggal->addDay()
                ) {
                    if (
                        ! in_array(
                            RondaScheduleClock::hariUntukTanggal($tanggal),
                            $jadwal->hari ?? [],
                            true
                        )
                    ) {
                        continue;
                    }

                    $waktuMulai = Carbon::parse(
                        $tanggal->toDateString().' '.$jadwal->waktu_mulai,
                        config('app.timezone')
                    );
                    $waktuSelesai = Carbon::parse(
                        $tanggal->toDateString().' '.$jadwal->waktu_selesai,
                        config('app.timezone')
                    );
                    if ($waktuSelesai->lte($waktuMulai)) {
                        $waktuSelesai->addDay();
                    }
                    if (
                        $waktuSelesai->gte($sekarang->copy()->startOfMinute())
                        || $waktuSelesai->lt($pengaturan->berlaku_sejak)
                    ) {
                        continue;
                    }

                    $totalDenda += $this->prosesJadwal(
                        $jadwal,
                        $tanggal,
                        $pengaturan->nominal,
                        $sekarang
                    );
                }
            });

        $this->info("Denda otomatis dibuat: {$totalDenda}.");

        return self::SUCCESS;
    }

    private function prosesJadwal(
        JadwalRonda $jadwal,
        Carbon $tanggal,
        int $nominal,
        Carbon $sekarang
    ): int {
        return DB::transaction(function () use (
            $jadwal,
            $tanggal,
            $nominal,
            $sekarang
        ) {
            $tanggalJadwal = $tanggal->toDateString();
            $waktuDiproses = $sekarang->toDateTimeString();
            $baruDiproses = DB::table('denda_ronda_diproses')->insertOrIgnore([
                'jadwal_ronda_id' => $jadwal->id,
                'tanggal_jadwal' => $tanggalJadwal,
                'diproses_pada' => $waktuDiproses,
                'created_at' => $waktuDiproses,
                'updated_at' => $waktuDiproses,
            ]);

            if ($baruDiproses === 0) {
                return 0;
            }

            $pesertaIds = collect($jadwal->peserta ?? [])
                ->map(fn ($id) => (int) $id)
                ->filter(fn (int $id) => $id > 0)
                ->unique()
                ->values();
            if ($pesertaIds->isEmpty()) {
                return 0;
            }

            $pesertaAktif = Pengguna::query()
                ->whereIn('id', $pesertaIds)
                ->where('status', 'aktif')
                ->pluck('id')
                ->map(fn ($id) => (int) $id);
            $sudahHadir = KehadiranRonda::query()
                ->where('jadwal_ronda_id', $jadwal->id)
                ->whereDate('tanggal', $tanggalJadwal)
                ->pluck('pengguna_id')
                ->map(fn ($id) => (int) $id);
            $sudahDidenda = DendaRonda::query()
                ->where('jadwal_ronda_id', $jadwal->id)
                ->whereDate('tanggal_denda', $tanggalJadwal)
                ->pluck('pengguna_id')
                ->map(fn ($id) => (int) $id);

            $belumHadir = $pesertaAktif
                ->diff($sudahHadir)
                ->diff($sudahDidenda)
                ->values();

            $belumHadir->each(fn (int $penggunaId) => DendaRonda::create([
                'jadwal_ronda_id' => $jadwal->id,
                'pengguna_id' => $penggunaId,
                'dibuat_oleh' => null,
                'tanggal_denda' => $tanggalJadwal,
                'nominal' => $nominal,
                'status' => 'belum_bayar',
            ]));

            return $belumHadir->count();
        });
    }
}
