<?php

namespace App\Http\Controllers\Api\WargaPJIurandanDendaRonda;

use App\Http\Controllers\Controller;
use App\Models\DendaRonda;
use App\Models\PengaturanDendaRonda;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class DendaRondaApiController extends Controller
{
    private const ROLE_BACA_DENDA = [
        'ketua_rt',
        'warga_pj_kegiatan_dan_jadwal_ronda',
        'warga_biasa',
        'warga_pj_iuran_dan_denda_ronda',
    ];

    private const ROLE_BACA_SEMUA_DENDA = [
        'ketua_rt',
        'warga_pj_iuran_dan_denda_ronda',
    ];

    public function index(Request $request)
    {
        $role = $this->pastikanBolehBaca($request);
        $filter = $request->validate([
            'nama' => ['nullable', 'string', 'max:150'],
            'bulan' => ['nullable', 'integer', 'between:1,12'],
            'tahun' => ['nullable', 'integer', 'between:2000,2100'],
        ]);
        $query = DendaRonda::query()
            ->with([
                'jadwalRonda:id,hari,waktu_mulai,waktu_selesai,gang',
                'pengguna:id,nama,gang,blok',
            ])
            ->latest('tanggal_denda')
            ->latest('id');

        if (! in_array($role, self::ROLE_BACA_SEMUA_DENDA, true)) {
            $query->where('pengguna_id', $request->user()->id);
        }

        if (! empty($filter['nama'])) {
            $nama = '%'.trim($filter['nama']).'%';
            $query->whereHas(
                'pengguna',
                fn ($penggunaQuery) => $penggunaQuery->where('nama', 'like', $nama)
            );
        }

        if (isset($filter['bulan'])) {
            $query->whereMonth('tanggal_denda', $filter['bulan']);
        }

        if (isset($filter['tahun'])) {
            $query->whereYear('tanggal_denda', $filter['tahun']);
        }

        $denda = $query->paginate(15);

        return response()->json([
            'berhasil' => true,
            'data' => $denda->items(),
            'meta' => [
                'current_page' => $denda->currentPage(),
                'last_page' => $denda->lastPage(),
                'total' => $denda->total(),
            ],
        ]);
    }

    public function nominal(Request $request)
    {
        $this->pastikanPengelola($request);
        $pengaturan = PengaturanDendaRonda::query()->find(1);

        return response()->json([
            'berhasil' => true,
            'data' => [
                'nominal' => $pengaturan?->nominal,
                'berlaku_sejak' => $pengaturan?->berlaku_sejak?->toIso8601String(),
            ],
        ]);
    }

    public function simpanNominal(Request $request)
    {
        $this->pastikanPengelola($request);
        $validated = $request->validate([
            'nominal' => ['required', 'integer', 'min:1'],
        ]);

        $pengaturan = DB::transaction(function () use ($validated, $request) {
            $pengaturan = PengaturanDendaRonda::query()
                ->lockForUpdate()
                ->find(1);
            if ($pengaturan === null) {
                $pengaturan = new PengaturanDendaRonda();
                $pengaturan->id = 1;
                $pengaturan->save();
            }

            $berlakuSejak = $pengaturan->berlaku_sejak
                ?? now(config('app.timezone'))->startOfDay();
            $pengaturan->update([
                'nominal' => $validated['nominal'],
                'berlaku_sejak' => $berlakuSejak,
                'diubah_oleh' => $request->user()->id,
            ]);

            return $pengaturan->refresh();
        });

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Nominal global denda ronda berhasil disimpan.',
            'data' => [
                'nominal' => $pengaturan->nominal,
                'berlaku_sejak' => $pengaturan->berlaku_sejak?->toIso8601String(),
            ],
        ]);
    }

    public function tandaiSudahBayar(Request $request, DendaRonda $dendaRonda)
    {
        $this->pastikanPengelola($request);
        if ($dendaRonda->status !== 'belum_bayar') {
            return response()->json([
                'berhasil' => false,
                'pesan' => 'Denda ini sudah berstatus sudah bayar.',
            ], 409);
        }

        DB::transaction(function () use ($dendaRonda) {
            $denda = DendaRonda::query()
                ->whereKey($dendaRonda->id)
                ->lockForUpdate()
                ->firstOrFail();
            if ($denda->status !== 'belum_bayar') {
                throw ValidationException::withMessages([
                    'status' => 'Denda ini sudah berstatus sudah bayar.',
                ]);
            }
            $denda->update([
                'status' => 'sudah_bayar',
                'dibayar_pada' => now(),
            ]);
        });

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Status denda berhasil diubah menjadi sudah bayar.',
            'data' => $dendaRonda->refresh()->load([
                'jadwalRonda:id,hari,waktu_mulai,waktu_selesai,gang',
                'pengguna:id,nama,gang,blok',
            ]),
        ]);
    }

    private function pastikanPengelola(Request $request): void
    {
        abort_unless(
            $request->user()->namaRole() === 'warga_pj_iuran_dan_denda_ronda',
            403
        );
    }

    private function pastikanBolehBaca(Request $request): string
    {
        $role = $request->user()->namaRole();
        abort_unless(in_array($role, self::ROLE_BACA_DENDA, true), 403);

        return $role;
    }
}
