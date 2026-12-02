<?php

namespace App\Support;

use App\Models\JadwalRonda;
use Carbon\Carbon;

class RondaScheduleClock
{
    private const HARI = [
        1 => 'Senin',
        2 => 'Selasa',
        3 => 'Rabu',
        4 => 'Kamis',
        5 => 'Jumat',
        6 => 'Sabtu',
        7 => 'Minggu',
    ];

    public static function hariUntukTanggal(Carbon $tanggal): string
    {
        return self::HARI[$tanggal->dayOfWeekIso];
    }

    public static function tanggalPelaksanaanSaatIni(
        JadwalRonda $jadwal,
        Carbon $sekarang
    ): ?Carbon {
        $hariTerjadwal = $jadwal->hari ?? [];
        $mulai = substr((string) $jadwal->waktu_mulai, 0, 5);
        $selesai = substr((string) $jadwal->waktu_selesai, 0, 5);
        $waktuSekarang = $sekarang->format('H:i');

        if ($mulai < $selesai) {
            if (
                ! in_array(self::hariUntukTanggal($sekarang), $hariTerjadwal, true)
                || $waktuSekarang < $mulai
                || $waktuSekarang > $selesai
            ) {
                return null;
            }

            return $sekarang->copy()->startOfDay();
        }

        if ($waktuSekarang >= $mulai) {
            return in_array(self::hariUntukTanggal($sekarang), $hariTerjadwal, true)
                ? $sekarang->copy()->startOfDay()
                : null;
        }

        if ($waktuSekarang <= $selesai) {
            $tanggalMulai = $sekarang->copy()->subDay()->startOfDay();

            return in_array(
                self::hariUntukTanggal($tanggalMulai),
                $hariTerjadwal,
                true
            )
                ? $tanggalMulai
                : null;
        }

        return null;
    }

    public static function tanggalUntukBadge(
        JadwalRonda $jadwal,
        Carbon $sekarang
    ): ?Carbon {
        $hariTerjadwal = $jadwal->hari ?? [];
        $hariIni = $sekarang->copy()->startOfDay();
        $tanggalMulaiKemarin = $hariIni->copy()->subDay();
        $mulai = substr((string) $jadwal->waktu_mulai, 0, 5);
        $selesai = substr((string) $jadwal->waktu_selesai, 0, 5);
        $waktuSekarang = $sekarang->format('H:i');

        if ($mulai < $selesai) {
            return in_array(self::hariUntukTanggal($hariIni), $hariTerjadwal, true)
                ? $hariIni
                : null;
        }

        $hariIniTerjadwal = in_array(
            self::hariUntukTanggal($hariIni),
            $hariTerjadwal,
            true
        );
        $hariKemarinTerjadwal = in_array(
            self::hariUntukTanggal($tanggalMulaiKemarin),
            $hariTerjadwal,
            true
        );

        if (
            $hariKemarinTerjadwal
            && ($waktuSekarang <= $selesai || ! $hariIniTerjadwal)
        ) {
            return $tanggalMulaiKemarin;
        }

        return $hariIniTerjadwal ? $hariIni : null;
    }

    public static function waktuSelesaiUntukTanggal(
        JadwalRonda $jadwal,
        Carbon $tanggalMulai
    ): Carbon {
        $waktuMulai = Carbon::parse(
            $tanggalMulai->toDateString().' '.substr(
                (string) $jadwal->waktu_mulai,
                0,
                5
            ),
            $tanggalMulai->getTimezone()
        );
        $waktuSelesai = Carbon::parse(
            $tanggalMulai->toDateString().' '.substr(
                (string) $jadwal->waktu_selesai,
                0,
                5
            ),
            $tanggalMulai->getTimezone()
        );

        if ($waktuSelesai->lte($waktuMulai)) {
            $waktuSelesai->addDay();
        }

        return $waktuSelesai;
    }
}
