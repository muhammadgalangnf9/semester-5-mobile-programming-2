<?php

namespace App\Http\Controllers\Api\WargaPJIurandanDendaRonda;

use App\Http\Controllers\Controller;
use App\Models\JadwalRonda;
use App\Models\KehadiranRonda;
use App\Support\RondaScheduleClock;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class RondaQrApiController extends Controller
{
    public function token(Request $request, JadwalRonda $jadwalRonda)
    {
        abort_unless(
            $request->user()->namaRole()
                === 'warga_pj_kegiatan_dan_jadwal_ronda',
            403
        );
        abort_unless($jadwalRonda->status === 'aktif', 404);

        $sekarang = now(config('app.timezone'));
        $tanggalPelaksanaan = RondaScheduleClock::tanggalPelaksanaanSaatIni(
            $jadwalRonda,
            $sekarang
        );
        if ($tanggalPelaksanaan === null) {
            throw ValidationException::withMessages([
                'jadwal_ronda' => 'QR hanya tersedia pada hari dan jam jadwal ronda.',
            ]);
        }

        $data = [
            'jadwal_id' => (int) $jadwalRonda->id,
            'tanggal' => $tanggalPelaksanaan->toDateString(),
            'berlaku_sampai' => $sekarang->timestamp + 60,
        ];
        $payload = rtrim(
            strtr(base64_encode(json_encode($data, JSON_THROW_ON_ERROR)), '+/', '-_'),
            '='
        );

        return response()->json([
            'berhasil' => true,
            'data' => [
                'token' => $payload.'.'.$this->tandaTangan($payload),
                'server_time' => $sekarang->timestamp,
                'berlaku_sampai' => $data['berlaku_sampai'],
            ],
        ]);
    }

    public function scan(Request $request)
    {
        $pengguna = $request->user();
        abort_unless(
            in_array($pengguna->namaRole(), [
                'ketua_rt',
                'warga_pj_kegiatan_dan_jadwal_ronda',
                'warga_biasa',
                'warga_pj_iuran_dan_denda_ronda',
            ], true),
            403
        );

        $validated = $request->validate([
            'token' => ['required', 'string', 'max:4096'],
        ]);
        [$jadwalId, $tanggal] = $this->validasiToken(
            $validated['token'],
            now(config('app.timezone'))
        );

        $jadwal = JadwalRonda::query()
            ->whereKey($jadwalId)
            ->where('status', 'aktif')
            ->first();
        if (! $jadwal) {
            throw ValidationException::withMessages([
                'token' => 'Jadwal ronda tidak aktif atau tidak ditemukan.',
            ]);
        }

        $sekarang = now(config('app.timezone'));
        $tanggalAktif = RondaScheduleClock::tanggalPelaksanaanSaatIni(
            $jadwal,
            $sekarang
        );
        if ($tanggalAktif === null || $tanggalAktif->toDateString() !== $tanggal) {
            throw ValidationException::withMessages([
                'token' => 'QR tidak berlaku untuk jadwal ronda saat ini.',
            ]);
        }

        if (! in_array((int) $pengguna->id, $jadwal->peserta ?? [], true)) {
            throw ValidationException::withMessages([
                'pengguna' => 'Akun Anda tidak terdaftar sebagai peserta jadwal ini.',
            ]);
        }

        $waktu = $sekarang->toDateTimeString();
        $hasilPencatatan = DB::transaction(function () use (
            $jadwal,
            $pengguna,
            $tanggal,
            $waktu
        ) {
            $jadwalTerkunci = JadwalRonda::query()
                ->whereKey($jadwal->id)
                ->lockForUpdate()
                ->firstOrFail();
            if ($jadwalTerkunci->status !== 'aktif') {
                return 'inactive';
            }
            if (! in_array((int) $pengguna->id, $jadwalTerkunci->peserta ?? [], true)) {
                return 'not_participant';
            }

            $sudahTercatat = KehadiranRonda::query()
                ->where('jadwal_ronda_id', $jadwalTerkunci->id)
                ->where('pengguna_id', $pengguna->id)
                ->whereDate('tanggal', $tanggal)
                ->exists();
            if ($sudahTercatat) {
                return 'duplicate';
            }

            KehadiranRonda::create([
                'jadwal_ronda_id' => $jadwalTerkunci->id,
                'pengguna_id' => $pengguna->id,
                'tanggal' => $tanggal,
                'waktu_scan' => $waktu,
            ]);

            return 'created';
        });
        if ($hasilPencatatan !== 'created') {
            $pesan = match ($hasilPencatatan) {
                'inactive' => 'Jadwal ronda sudah tidak aktif.',
                'not_participant' => 'Akun Anda tidak terdaftar sebagai peserta jadwal ini.',
                default => 'Kehadiran Anda untuk jadwal ini sudah tercatat.',
            };

            return response()->json([
                'berhasil' => false,
                'pesan' => $pesan,
            ], $hasilPencatatan === 'duplicate' ? 409 : 422);
        }

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Kehadiran ronda berhasil dicatat.',
            'data' => [
                'jadwal_ronda_id' => $jadwal->id,
                'tanggal' => $tanggal,
                'waktu_scan' => $waktu,
            ],
        ]);
    }

    private function validasiToken(string $token, Carbon $sekarang): array
    {
        $bagian = explode('.', $token, 2);
        if (count($bagian) !== 2) {
            throw ValidationException::withMessages([
                'token' => 'QR ronda tidak valid.',
            ]);
        }

        [$payload, $signature] = $bagian;
        if (! hash_equals($this->tandaTangan($payload), $signature)) {
            throw ValidationException::withMessages([
                'token' => 'Tanda tangan QR tidak valid.',
            ]);
        }

        $base64 = strtr($payload, '-_', '+/');
        $base64 .= str_repeat('=', (4 - strlen($base64) % 4) % 4);
        $json = base64_decode($base64, true);
        $data = $json === false ? null : json_decode($json, true);
        if (
            ! is_array($data)
            || ! is_numeric($data['jadwal_id'] ?? null)
            || ! is_string($data['tanggal'] ?? null)
            || ! is_numeric($data['berlaku_sampai'] ?? null)
        ) {
            throw ValidationException::withMessages([
                'token' => 'Isi QR ronda tidak valid.',
            ]);
        }

        $berlakuSampai = (int) $data['berlaku_sampai'];
        if ($berlakuSampai <= $sekarang->timestamp) {
            throw ValidationException::withMessages([
                'token' => 'QR ronda sudah kedaluwarsa. Pindai QR terbaru.',
            ]);
        }

        return [(int) $data['jadwal_id'], $data['tanggal']];
    }

    private function tandaTangan(string $payload): string
    {
        return hash_hmac('sha256', $payload, (string) config('app.key'));
    }
}
