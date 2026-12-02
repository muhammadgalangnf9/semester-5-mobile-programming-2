<?php

namespace App\Http\Controllers\Api\WargaPJIurandanDendaRonda;

use App\Http\Controllers\Controller;
use App\Models\KehadiranRonda;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Pagination\LengthAwarePaginator;

class RondaKehadiranApiController extends Controller
{
    public function pribadi(Request $request): JsonResponse
    {
        $riwayat = KehadiranRonda::query()
            ->where('pengguna_id', $request->user()->id)
            ->with('jadwalRonda:id,hari,waktu_mulai,waktu_selesai,gang')
            ->orderByDesc('tanggal')
            ->orderByDesc('waktu_scan')
            ->orderByDesc('id')
            ->paginate(15);

        return $this->responseRiwayat($riwayat, false);
    }

    public function peserta(Request $request): JsonResponse
    {
        abort_unless(
            in_array($request->user()->namaRole(), [
                'ketua_rt',
                'warga_pj_kegiatan_dan_jadwal_ronda',
            ], true),
            403
        );

        $query = KehadiranRonda::query()
            ->with([
                'pengguna:id,nama,gang,blok',
                'jadwalRonda:id,hari,waktu_mulai,waktu_selesai,gang',
            ])
            ->orderByDesc('tanggal')
            ->orderByDesc('waktu_scan')
            ->orderByDesc('id');

        return $this->responseRiwayat($query->paginate(15), true);
    }

    private function responseRiwayat(
        LengthAwarePaginator $riwayat,
        bool $sertakanPeserta
    ): JsonResponse {
        $data = $riwayat->getCollection()->map(function (
            KehadiranRonda $kehadiran
        ) use ($sertakanPeserta) {
            $jadwal = $kehadiran->jadwalRonda;
            $item = [
                'id' => $kehadiran->id,
                'tanggal' => $kehadiran->tanggal?->toDateString(),
                'waktu_scan' => $kehadiran->waktu_scan?->format('H:i'),
                'jadwal_ronda' => $jadwal === null ? null : [
                    'id' => $jadwal->id,
                    'hari' => $jadwal->hari,
                    'waktu_mulai' => $jadwal->waktu_mulai,
                    'waktu_selesai' => $jadwal->waktu_selesai,
                    'gang' => $jadwal->gang,
                ],
            ];

            if ($sertakanPeserta) {
                $pengguna = $kehadiran->pengguna;
                $item['pengguna'] = $pengguna === null ? null : [
                    'id' => $pengguna->id,
                    'nama' => $pengguna->nama,
                    'gang' => $pengguna->gang,
                    'blok' => $pengguna->blok,
                ];
            }

            return $item;
        })->values();

        return response()->json([
            'berhasil' => true,
            'data' => $data,
            'meta' => [
                'current_page' => $riwayat->currentPage(),
                'last_page' => $riwayat->lastPage(),
                'per_page' => $riwayat->perPage(),
                'total' => $riwayat->total(),
            ],
        ]);
    }
}
