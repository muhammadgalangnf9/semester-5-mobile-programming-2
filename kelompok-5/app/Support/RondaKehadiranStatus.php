<?php

namespace App\Support;

use App\Models\JadwalRonda;
use App\Models\KehadiranRonda;
use Carbon\Carbon;

class RondaKehadiranStatus
{
    public static function untukPengguna(
        JadwalRonda $jadwal,
        int $penggunaId,
        Carbon $sekarang
    ): ?string {
        if (
            $jadwal->status !== 'aktif'
            || ! in_array(
                $penggunaId,
                array_map('intval', $jadwal->peserta ?? []),
                true
            )
        ) {
            return null;
        }

        $tanggal = RondaScheduleClock::tanggalUntukBadge($jadwal, $sekarang);
        if ($tanggal === null) {
            return null;
        }

        $hadir = KehadiranRonda::query()
            ->where('jadwal_ronda_id', $jadwal->id)
            ->where('pengguna_id', $penggunaId)
            ->whereDate('tanggal', $tanggal->toDateString())
            ->exists();

        if ($hadir) {
            return 'hadir';
        }

        $waktuSelesai = RondaScheduleClock::waktuSelesaiUntukTanggal(
            $jadwal,
            $tanggal
        );

        return $sekarang->gte($waktuSelesai->addMinute())
            ? 'tidak_hadir'
            : 'belum_hadir';
    }
}
