<?php

namespace App\Http\Controllers\Api\WargaPJIurandanDendaRonda;

use App\Http\Controllers\Controller;
use App\Models\Iuran;
use App\Models\IuranSampahPembayaran;
use App\Models\Kegiatan;
use App\Models\Pengguna;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class IuranApiController extends Controller
{
    private const ROLE_PENGELOLA = 'warga_pj_iuran_dan_denda_ronda';

    private const SEMUA_GANG = 'Semua Gang';

    private const ROLE_PESERTA_IURAN = [
        'warga_pj_kegiatan_dan_jadwal_ronda',
        'warga_biasa',
        'warga_pj_iuran_dan_denda_ronda',
    ];

    private function penggunaBolehKelola(Request $request): bool
    {
        return $request->user()->namaRole() === self::ROLE_PENGELOLA;
    }

    private function pastikanPengelola(Request $request): void
    {
        abort_unless($this->penggunaBolehKelola($request), 403);
    }

    private function pastikanBolehBaca(Request $request): void
    {
        abort_unless(
            in_array($request->user()->namaRole(), [
                'ketua_rt',
                'warga_pj_kegiatan_dan_jadwal_ronda',
                'warga_biasa',
                self::ROLE_PENGELOLA,
            ], true),
            403
        );
    }

    private function queryTerlihatOleh(Request $request)
    {
        $query = Iuran::with('kegiatan:id,nama_kegiatan,status')
            ->latest();

        if (! $this->penggunaBolehKelola($request)) {
            $gang = $request->user()->gang;
            $query->where(function ($gangQuery) use ($gang) {
                $gangQuery->where('gang', self::SEMUA_GANG);

                if ($gang) {
                    $gangQuery->orWhere('gang', $gang);
                }
            });
        }

        return $query;
    }

    public function index(Request $request)
    {
        $this->pastikanBolehBaca($request);
        $filter = $request->validate([
            'search' => ['nullable', 'string', 'max:150'],
            'bulan' => ['nullable', 'integer', 'between:1,12'],
            'tahun' => ['nullable', 'integer', 'between:2000,2100'],
        ]);
        $query = $this->queryTerlihatOleh($request);

        if (! empty($filter['search'])) {
            $search = '%'.trim($filter['search']).'%';
            $query->where(function ($searchQuery) use ($search) {
                $searchQuery->where('nama_iuran', 'like', $search)
                    ->orWhere('kegiatan_custom', 'like', $search)
                    ->orWhereHas(
                        'kegiatan',
                        fn ($kegiatanQuery) => $kegiatanQuery
                            ->where('nama_kegiatan', 'like', $search)
                    );
            });
        }

        if (isset($filter['bulan'])) {
            $query->whereMonth('created_at', $filter['bulan']);
        }

        if (isset($filter['tahun'])) {
            $query->whereYear('created_at', $filter['tahun']);
        }

        $iuran = $query->paginate(10);
        $daftarIuran = $iuran->items();
        $this->tambahkanStatusPembayaranSampah(
            $daftarIuran,
            (int) $request->user()->id
        );

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Daftar iuran berhasil diambil.',
            'data' => $daftarIuran,
            'meta' => [
                'current_page' => $iuran->currentPage(),
                'last_page' => $iuran->lastPage(),
                'total' => $iuran->total(),
            ],
            'kegiatan_disetujui' => $this->penggunaBolehKelola($request)
                ? $this->kegiatanTersedia()
                : [],
        ]);
    }

    public function opsi(Request $request)
    {
        $this->pastikanPengelola($request);

        return response()->json([
            'berhasil' => true,
            'data' => [
                'gang' => [...$this->daftarGang(), self::SEMUA_GANG],
                'kegiatan_disetujui' => $this->kegiatanTersedia(),
            ],
        ]);
    }

    public function show(Request $request, Iuran $iuran)
    {
        $this->pastikanBolehBaca($request);
        abort_unless(
            $this->penggunaBolehKelola($request)
                || $iuran->gang === self::SEMUA_GANG
                || $iuran->gang === $request->user()->gang,
            404
        );
        $this->tambahkanStatusPembayaranSampah(
            [$iuran],
            (int) $request->user()->id
        );

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Detail iuran berhasil diambil.',
            'data' => $iuran->load('kegiatan:id,nama_kegiatan,status'),
        ]);
    }

    public function store(Request $request)
    {
        $this->pastikanPengelola($request);
        $this->tolakInputAktualSebelumDibuat($request);

        $iuran = Iuran::create($this->validasi($request));

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Iuran berhasil ditambahkan.',
            'data' => $iuran->load('kegiatan:id,nama_kegiatan,status'),
        ], 201);
    }

    public function simpanAktual(Request $request, Iuran $iuran)
    {
        $this->pastikanPengelola($request);
        abort_unless(! $this->iuranSampah($iuran), 409);
        abort_unless($iuran->total_terkumpul === null, 409);

        $validated = $request->validate([
            'total_terkumpul' => ['required', 'integer', 'min:0'],
        ]);
        $iuran->update($validated);

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Aktual hasil iuran berhasil disimpan.',
            'data' => $iuran->load('kegiatan:id,nama_kegiatan,status'),
        ]);
    }

    public function pembayaranSampah(Request $request, Iuran $iuran)
    {
        $this->pastikanPengelola($request);
        abort_unless($this->iuranSampah($iuran), 404);
        $tahun = $this->tahunIuran($iuran);

        $warga = $this->queryWargaDalamCakupan($iuran)
            ->orderBy('blok')
            ->orderBy('nama')
            ->get(['id', 'nama', 'gang', 'blok']);
        $pembayaran = IuranSampahPembayaran::query()
            ->where('iuran_id', $iuran->id)
            ->whereYear('periode', $tahun)
            ->get()
            ->groupBy('pengguna_id');

        $kelompokBlok = $warga
            ->groupBy(fn (Pengguna $pengguna) => $this->labelBlok($pengguna->blok))
            ->sortKeys()
            ->map(function ($wargaDalamBlok, string $blok) use ($pembayaran, $tahun) {
                return [
                    'blok' => $blok,
                    'warga' => $wargaDalamBlok
                        ->map(function (Pengguna $pengguna) use ($pembayaran, $tahun) {
                            $catatanPeriode = $pembayaran
                                ->get($pengguna->id, collect())
                                ->keyBy(fn (IuranSampahPembayaran $catatan) => $catatan->periode->format('Y-m'));

                            return [
                                'id' => (int) $pengguna->id,
                                'nama' => $pengguna->nama,
                                'gang' => $pengguna->gang,
                                'blok' => $pengguna->blok,
                                'status_bulanan' => $this->statusBulananTahun(
                                    $catatanPeriode,
                                    $tahun
                                ),
                            ];
                        })
                        ->values(),
                ];
            })
            ->values();
        $wargaIds = $warga->pluck('id')->map(fn ($id) => (int) $id)->flip();
        $pembayaranLunas = $pembayaran
            ->flatten()
            ->filter(fn (IuranSampahPembayaran $catatan) => $catatan->dibayar_pada !== null
                && $wargaIds->has((int) $catatan->pengguna_id));
        $bulan = collect(range(1, 12))
            ->map(function (int $nomorBulan) use ($tahun, $pembayaranLunas, $warga, $iuran) {
                $periode = sprintf('%04d-%02d', $tahun, $nomorBulan);
                $jumlahLunas = $pembayaranLunas
                    ->filter(fn (IuranSampahPembayaran $catatan) => $catatan->periode->format('Y-m') === $periode)
                    ->count();

                return [
                    'bulan' => $nomorBulan,
                    'nama' => $this->namaBulan($nomorBulan),
                    'periode' => $periode,
                    'jumlah_lunas' => $jumlahLunas,
                    'jumlah_warga' => $warga->count(),
                    'total_terkumpul' => $jumlahLunas * $iuran->nominal_per_bulan,
                ];
            });

        return response()->json([
            'berhasil' => true,
            'data' => [
                'tahun' => $tahun,
                'nominal_per_bulan' => $iuran->nominal_per_bulan,
                'jumlah_warga' => $warga->count(),
                'jumlah_lunas' => $bulan->sum('jumlah_lunas'),
                'total_terkumpul' => $bulan->sum('total_terkumpul'),
                'bulan' => $bulan->values(),
                'blok' => $kelompokBlok,
            ],
        ]);
    }

    public function ubahPembayaranSampah(Request $request, Iuran $iuran)
    {
        $this->pastikanPengelola($request);
        abort_unless($this->iuranSampah($iuran), 404);
        $validated = $request->validate([
            'pengguna_id' => ['required', 'integer'],
            'periode' => ['required', 'date_format:Y-m'],
            'dibayar' => ['required', 'boolean'],
        ]);
        if (substr($validated['periode'], 0, 4) !== (string) $this->tahunIuran($iuran)) {
            throw ValidationException::withMessages([
                'periode' => 'Bulan pembayaran harus berada pada tahun kartu iuran.',
            ]);
        }

        $pengguna = $this->queryWargaDalamCakupan($iuran)
            ->whereKey($validated['pengguna_id'])
            ->first();
        if ($pengguna === null) {
            throw ValidationException::withMessages([
                'pengguna_id' => 'Warga tidak termasuk dalam cakupan gang iuran ini.',
            ]);
        }

        $periode = Carbon::createFromFormat(
            '!Y-m',
            $validated['periode'],
            config('app.timezone')
        )->toDateString();
        $catatan = IuranSampahPembayaran::query()
            ->where('iuran_id', $iuran->id)
            ->where('pengguna_id', $pengguna->id)
            ->whereDate('periode', $periode)
            ->first();

        if ($catatan === null && $validated['dibayar']) {
            $catatan = IuranSampahPembayaran::create([
                'iuran_id' => $iuran->id,
                'pengguna_id' => $pengguna->id,
                'periode' => $periode,
                'dibayar_pada' => now(config('app.timezone')),
            ]);
        } elseif ($catatan !== null) {
            if ($validated['dibayar'] && $catatan->dibayar_pada === null) {
                $catatan->dibayar_pada = now(config('app.timezone'));
                $catatan->save();
            } elseif (! $validated['dibayar'] && $catatan->dibayar_pada !== null) {
                $catatan->dibayar_pada = null;
                $catatan->save();
            }
        }

        return response()->json([
            'berhasil' => true,
            'data' => [
                'pengguna_id' => (int) $pengguna->id,
                'periode' => $validated['periode'],
                'sudah_bayar' => $catatan?->dibayar_pada !== null,
                'dibayar_pada' => $catatan?->dibayar_pada,
            ],
        ]);
    }

    public function update(Request $request, Iuran $iuran)
    {
        $this->pastikanPengelola($request);
        $this->tolakInputAktualSebelumDibuat($request, $iuran);

        $validated = $this->validasi($request, $iuran);
        $this->pastikanDataTahunanBolehDiubah($iuran, $validated);
        $iuran->update($validated);

        return response()->json([
            'berhasil' => true,
            'pesan' => 'Iuran berhasil diperbarui.',
            'data' => $iuran->load('kegiatan:id,nama_kegiatan,status'),
        ]);
    }

    private function tolakInputAktualSebelumDibuat(
        Request $request,
        ?Iuran $iuran = null
    ): void {
        if (
            $request->filled('total_terkumpul')
            && ($iuran === null || $iuran->total_terkumpul === null)
        ) {
            throw ValidationException::withMessages([
                'total_terkumpul' => 'Masukkan aktual awal melalui detail iuran.',
            ]);
        }
    }

    private function validasi(Request $request, ?Iuran $iuran = null): array
    {
        $jenisIuran = $request->input('jenis_iuran', $iuran?->jenis_iuran ?? 'kegiatan');
        $request->merge(['jenis_iuran' => $jenisIuran]);
        if (! in_array($jenisIuran, ['kegiatan', 'custom', 'sampah'], true)) {
            throw ValidationException::withMessages([
                'jenis_iuran' => 'Jenis iuran tidak valid.',
            ]);
        }
        if ($jenisIuran === 'sampah') {
            $request->merge([
                'kegiatan_id' => null,
                'kegiatan_custom' => null,
            ]);
        }

        if ($request->filled('kegiatan_id') && $request->filled('kegiatan_custom')) {
            throw ValidationException::withMessages([
                'kegiatan_custom' => 'Pilih kegiatan disetujui atau isi nama kegiatan custom, bukan keduanya.',
            ]);
        }

        $kegiatanRule = Rule::exists('kegiatan', 'id')
            ->where(function ($query) use ($iuran) {
                $query->where('status', 'disetujui');

                if ($iuran?->kegiatan_id) {
                    $query->orWhere('id', $iuran->kegiatan_id);
                }
            });

        $uniqueKegiatanRule = Rule::unique('iuran', 'kegiatan_id');
        if ($iuran) {
            $uniqueKegiatanRule->ignore($iuran->id);
        }

        $validated = $request->validate([
            'jenis_iuran' => ['required', Rule::in(['kegiatan', 'custom', 'sampah'])],
            'nominal_per_bulan' => [
                $jenisIuran === 'sampah' ? 'required' : 'nullable',
                'integer',
                'min:1',
            ],
            'tahun' => [
                $jenisIuran === 'sampah' ? 'required' : 'nullable',
                'integer',
                'min:2000',
                'max:2100',
            ],
            'kegiatan_id' => [
                'nullable',
                'integer',
                $kegiatanRule,
                $uniqueKegiatanRule,
            ],
            'kegiatan_custom_mode' => ['sometimes', 'boolean'],
            'kegiatan_custom' => [
                Rule::requiredIf($request->boolean('kegiatan_custom_mode')),
                'nullable',
                'string',
                'max:150',
            ],
            'nama_iuran' => ['required', 'string', 'max:150'],
            'deskripsi' => ['nullable', 'string'],
            'tujuan_iuran' => ['required', 'string', 'max:255'],
            'total_iuran' => ['nullable', 'integer', 'min:1'],
            'total_terkumpul' => $iuran?->total_terkumpul !== null
                ? ['required', 'integer', 'min:0']
                : ['nullable', 'integer', 'min:0'],
            'gang' => ['required', Rule::in($this->daftarGang())],
        ], [
            'kegiatan_id.exists' => 'Kegiatan harus sudah disetujui.',
            'kegiatan_id.unique' => 'Kegiatan tersebut sudah terhubung ke iuran lain.',
            'total_iuran.min' => 'Total iuran harus lebih dari nol.',
        ]);

        if (! array_key_exists('total_iuran', $validated)) {
            $validated['total_iuran'] = null;
        }
        if (! array_key_exists('total_terkumpul', $validated)) {
            $validated['total_terkumpul'] = null;
        }
        if ($jenisIuran !== 'sampah') {
            $validated['tahun'] = null;
        }

        unset($validated['kegiatan_custom_mode']);

        return $validated;
    }

    private function kegiatanTersedia()
    {
        return Kegiatan::query()
            ->where('status', 'disetujui')
            ->whereDoesntHave('iuran')
            ->orderByDesc('tanggal_mulai')
            ->get(['id', 'nama_kegiatan', 'tanggal_mulai']);
    }

    private function queryWargaDalamCakupan(Iuran $iuran)
    {
        $query = Pengguna::query()
            ->where(function ($roleQuery) {
                $roleQuery->whereHas('role', fn ($query) => $query->whereIn(
                    'nama_role',
                    self::ROLE_PESERTA_IURAN
                ))->orWhere('role_id', 4);
            })
            ->where('status', 'aktif');

        if ($iuran->gang !== self::SEMUA_GANG) {
            $query->where('gang', $iuran->gang);
        }

        return $query;
    }

    private function iuranSampah(Iuran $iuran): bool
    {
        return $iuran->jenis_iuran === 'sampah'
            || $iuran->nominal_per_bulan !== null;
    }

    private function tambahkanStatusPembayaranSampah(
        array $daftarIuran,
        int $penggunaId
    ): void {
        $iuranSampah = collect($daftarIuran)
            ->filter(fn (Iuran $iuran) => $this->iuranSampah($iuran));
        if ($iuranSampah->isEmpty()) {
            return;
        }

        $pembayaranPerIuran = IuranSampahPembayaran::query()
            ->whereIn('iuran_id', $iuranSampah->pluck('id'))
            ->where('pengguna_id', $penggunaId)
            ->whereNotNull('dibayar_pada')
            ->get()
            ->groupBy('iuran_id');

        $iuranSampah->each(function (Iuran $iuran) use ($pembayaranPerIuran) {
            $tahun = $this->tahunIuran($iuran);
            $catatan = $pembayaranPerIuran
                ->get($iuran->id, collect())
                ->filter(fn (IuranSampahPembayaran $pembayaran) => $pembayaran->periode->year === $tahun)
                ->keyBy(fn (IuranSampahPembayaran $pembayaran) => $pembayaran->periode->format('Y-m'));
            $statusBulanan = $this->statusBulananTahun($catatan, $tahun);
            $iuran->setAttribute('tahun', $tahun);
            $iuran->setAttribute(
                'status_pembayaran_anda',
                collect($statusBulanan)->every(fn (array $status) => $status['sudah_bayar'])
            );
            $iuran->setAttribute(
                'status_pembayaran_bulanan_anda',
                $statusBulanan
            );
        });
    }

    private function tahunIuran(Iuran $iuran): int
    {
        return (int) ($iuran->tahun ?? now(config('app.timezone'))->year);
    }

    private function statusBulananTahun(Collection $catatanPeriode, int $tahun): array
    {
        return collect(range(1, 12))
            ->map(function (int $nomorBulan) use ($catatanPeriode, $tahun) {
                $periode = sprintf('%04d-%02d', $tahun, $nomorBulan);
                $catatan = $catatanPeriode->get($periode);

                return [
                    'bulan' => $nomorBulan,
                    'nama' => $this->namaBulan($nomorBulan),
                    'periode' => $periode,
                    'sudah_bayar' => $catatan?->dibayar_pada !== null,
                    'dibayar_pada' => $catatan?->dibayar_pada,
                ];
            })
            ->all();
    }

    private function namaBulan(int $nomorBulan): string
    {
        return [
            1 => 'Januari',
            2 => 'Februari',
            3 => 'Maret',
            4 => 'April',
            5 => 'Mei',
            6 => 'Juni',
            7 => 'Juli',
            8 => 'Agustus',
            9 => 'September',
            10 => 'Oktober',
            11 => 'November',
            12 => 'Desember',
        ][$nomorBulan];
    }

    private function pastikanDataTahunanBolehDiubah(Iuran $iuran, array $validated): void
    {
        if (! $this->iuranSampah($iuran)) {
            return;
        }

        $sudahAdaPembayaran = IuranSampahPembayaran::query()
            ->where('iuran_id', $iuran->id)
            ->whereNotNull('dibayar_pada')
            ->exists();
        if (! $sudahAdaPembayaran) {
            return;
        }

        if (
            ($validated['jenis_iuran'] ?? null) !== 'sampah'
            || (int) ($validated['tahun'] ?? 0) !== $this->tahunIuran($iuran)
            || (int) ($validated['nominal_per_bulan'] ?? 0) !== (int) $iuran->nominal_per_bulan
            || ($validated['gang'] ?? null) !== $iuran->gang
        ) {
            throw ValidationException::withMessages([
                'tahun' => 'Jenis, tahun, nominal, dan cakupan gang tidak dapat diubah setelah pembayaran dicatat.',
            ]);
        }
    }

    private function labelBlok(?string $blok): string
    {
        $blok = trim((string) $blok);

        return $blok === '' || $blok === '-'
            ? 'Blok belum diatur'
            : $blok;
    }

    private function daftarGang(): array
    {
        return [
            'Gang E6',
            'Gang E4/E5',
            'Gang E2/E3',
            'Gang C16/E1',
        ];
    }
}
