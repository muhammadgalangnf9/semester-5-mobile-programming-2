<?php

namespace App\Http\Controllers\Web;

use App\Http\Controllers\Controller;
use App\Models\Iuran;
use App\Models\Kegiatan;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class IuranController extends Controller
{
    private const ROLE_PENGELOLA = 'warga_pj_iuran_dan_denda_ronda';

    private const SEMUA_GANG = 'Semua Gang';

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

        return view('iuran.index', [
            'iurans' => $this->queryTerlihatOleh($request)->paginate(10),
            'kegiatanDisetujui' => $this->penggunaBolehKelola($request)
                ? $this->kegiatanTersedia()
                : collect(),
            'bolehKelola' => $this->penggunaBolehKelola($request),
        ]);
    }

    public function create(Request $request)
    {
        $this->pastikanPengelola($request);

        return view('iuran.form', [
            'iuran' => new Iuran(),
            'kegiatanDisetujui' => $this->kegiatanTersedia(),
            'gang' => $this->daftarGang(),
            'selectedKegiatanId' => $request->query('kegiatan_id'),
        ]);
    }

    public function store(Request $request)
    {
        $this->pastikanPengelola($request);
        $this->tolakInputAktualSebelumDibuat($request);

        Iuran::create($this->validasi($request));

        return redirect()
            ->route('iuran.index')
            ->with('success', 'Iuran berhasil ditambahkan.');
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

        $iuran->load('kegiatan:id,nama_kegiatan,status');

        return view('iuran.show', [
            'iuran' => $iuran,
            'bolehKelola' => $this->penggunaBolehKelola($request),
        ]);
    }

    public function simpanAktual(Request $request, Iuran $iuran)
    {
        $this->pastikanPengelola($request);
        abort_unless($iuran->total_terkumpul === null, 409);

        $validated = $request->validate([
            'total_terkumpul' => ['required', 'integer', 'min:0'],
        ]);
        $iuran->update($validated);

        return redirect()
            ->route('iuran.show', $iuran)
            ->with('success', 'Aktual hasil iuran berhasil disimpan.');
    }

    public function edit(Request $request, Iuran $iuran)
    {
        $this->pastikanPengelola($request);
        $iuran->load('kegiatan:id,nama_kegiatan,status');
        $kegiatan = $this->kegiatanTersedia();

        if ($iuran->kegiatan && ! $kegiatan->contains('id', $iuran->kegiatan_id)) {
            $kegiatan->prepend($iuran->kegiatan);
        }

        return view('iuran.form', [
            'iuran' => $iuran,
            'kegiatanDisetujui' => $kegiatan,
            'gang' => $this->daftarGang(),
            'selectedKegiatanId' => $iuran->kegiatan_id,
        ]);
    }

    public function update(Request $request, Iuran $iuran)
    {
        $this->pastikanPengelola($request);
        $this->tolakInputAktualSebelumDibuat($request, $iuran);

        $iuran->update($this->validasi($request, $iuran));

        return redirect()
            ->route('iuran.show', $iuran)
            ->with('success', 'Iuran berhasil diperbarui.');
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
        $pilihanKegiatan = $request->input('kegiatan_pilihan');
        $kegiatanCustomDipilih = $pilihanKegiatan === 'custom';
        $jenisIuran = $request->input('jenis_iuran', $iuran?->jenis_iuran ?? 'kegiatan');
        if ($jenisIuran === 'sampah') {
            $pilihanKegiatan = '';
        }
        $request->merge([
            'kegiatan_id' => $kegiatanCustomDipilih || $pilihanKegiatan === ''
                ? null
                : $pilihanKegiatan,
            'kegiatan_custom' => $kegiatanCustomDipilih
                ? $request->input('kegiatan_custom')
                : null,
        ]);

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

        return $request->validate([
            'jenis_iuran' => ['required', Rule::in(['kegiatan', 'custom', 'sampah'])],
            'nominal_per_bulan' => [
                $jenisIuran === 'sampah' ? 'required' : 'nullable',
                'integer',
                'min:1',
            ],
            'kegiatan_id' => [
                'nullable',
                'integer',
                $kegiatanRule,
                $uniqueKegiatanRule,
            ],
            'kegiatan_custom' => [
                Rule::requiredIf($kegiatanCustomDipilih),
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
    }

    private function kegiatanTersedia()
    {
        return Kegiatan::query()
            ->where('status', 'disetujui')
            ->whereDoesntHave('iuran')
            ->orderByDesc('tanggal_mulai')
            ->get(['id', 'nama_kegiatan', 'tanggal_mulai']);
    }

    private function daftarGang(): array
    {
        return [
            'Gang E6',
            'Gang E4/E5',
            'Gang E2/E3',
            'Gang C16/E1',
            self::SEMUA_GANG,
        ];
    }
}
