@extends('layouts.app')

@section('title', ($iuran->exists ? 'Edit' : 'Tambah') . ' Iuran - SIPEKAT')
@section('header', $iuran->exists ? 'Edit Iuran' : 'Tambah Iuran')

@section('content')
@php
    $selectedJenisIuran = old('jenis_iuran', $iuran->jenis_iuran ?? 'kegiatan');
    $selectedKegiatanPilihan = old(
        'kegiatan_pilihan',
        $iuran->kegiatan_custom ? 'custom' : ($selectedKegiatanId ?? '')
    );
@endphp
<div class="mx-auto max-w-3xl rounded-xl border border-gray-200 bg-white p-6 shadow-sm">
    <form action="{{ $iuran->exists ? route('iuran.update', $iuran) : route('iuran.store') }}"
          method="POST" class="space-y-5">
        @csrf
        @if ($iuran->exists)
            @method('PUT')
        @endif

        <div>
            <label for="nama_iuran" class="mb-1 block text-sm font-medium text-gray-700">Nama Iuran</label>
            <input id="nama_iuran" name="nama_iuran" value="{{ old('nama_iuran', $iuran->nama_iuran) }}"
                   required maxlength="150"
                   class="w-full rounded-lg border border-gray-300 px-3 py-2">
            @error('nama_iuran') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div>
            <label for="deskripsi" class="mb-1 block text-sm font-medium text-gray-700">Deskripsi (opsional)</label>
            <textarea id="deskripsi" name="deskripsi" rows="3"
                      class="w-full rounded-lg border border-gray-300 px-3 py-2">{{ old('deskripsi', $iuran->deskripsi) }}</textarea>
            @error('deskripsi') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div>
            <label for="jenis_iuran" class="mb-1 block text-sm font-medium text-gray-700">Jenis Iuran</label>
            <select id="jenis_iuran" name="jenis_iuran" required
                    class="w-full rounded-lg border border-gray-300 px-3 py-2">
                <option value="kegiatan" @selected($selectedJenisIuran === 'kegiatan')>Iuran kegiatan</option>
                <option value="custom" @selected($selectedJenisIuran === 'custom')>Iuran custom</option>
                <option value="sampah" @selected($selectedJenisIuran === 'sampah')>Iuran Sampah</option>
            </select>
            @error('jenis_iuran') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div id="nominal_sampah_container" class="{{ $selectedJenisIuran === 'sampah' ? '' : 'hidden' }}">
            <label for="nominal_per_bulan" class="mb-1 block text-sm font-medium text-gray-700">Nominal Iuran Sampah per Bulan (Rp)</label>
            <input id="nominal_per_bulan" name="nominal_per_bulan" type="number" min="1" step="1"
                   value="{{ old('nominal_per_bulan', $iuran->nominal_per_bulan) }}"
                   class="w-full rounded-lg border border-gray-300 px-3 py-2">
            @error('nominal_per_bulan') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div>
            <label for="tujuan_iuran" class="mb-1 block text-sm font-medium text-gray-700">Tujuan Iuran</label>
            <input id="tujuan_iuran" name="tujuan_iuran" value="{{ old('tujuan_iuran', $iuran->tujuan_iuran) }}"
                   required maxlength="255"
                   class="w-full rounded-lg border border-gray-300 px-3 py-2">
            @error('tujuan_iuran') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div>
            <label for="total_iuran" class="mb-1 block text-sm font-medium text-gray-700">Target Total Iuran (Rp, opsional)</label>
            <input id="total_iuran" name="total_iuran" type="number" min="1" step="1"
                   value="{{ old('total_iuran', $iuran->total_iuran) }}"
                   class="w-full rounded-lg border border-gray-300 px-3 py-2">
            <p class="mt-1 text-xs text-gray-500">Kosongkan jika belum ditentukan.</p>
            @error('total_iuran') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        @if ($iuran->exists && $iuran->total_terkumpul !== null)
            <div>
                <label for="total_terkumpul" class="mb-1 block text-sm font-medium text-gray-700">Aktual hasil iuran (Rp, opsional)</label>
                <input id="total_terkumpul" name="total_terkumpul" type="number" min="0" step="1"
                       value="{{ old('total_terkumpul', $iuran->total_terkumpul) }}"
                       required
                       class="w-full rounded-lg border border-gray-300 px-3 py-2">
                <p class="mt-1 text-xs text-gray-500">Masukkan jumlah dana aktual yang sudah terkumpul.</p>
                @error('total_terkumpul') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
            </div>
        @endif

        <div>
            <label for="gang" class="mb-1 block text-sm font-medium text-gray-700">Cakupan Gang</label>
            <select id="gang" name="gang" required class="w-full rounded-lg border border-gray-300 px-3 py-2">
                <option value="">Pilih gang</option>
                @foreach ($gang as $namaGang)
                    <option value="{{ $namaGang }}" @selected(old('gang', $iuran->gang) === $namaGang)>
                        {{ $namaGang }}
                    </option>
                @endforeach
            </select>
            @error('gang') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div>
            <label for="kegiatan_pilihan" class="mb-1 block text-sm font-medium text-gray-700">Kegiatan Disetujui (opsional)</label>
            <select id="kegiatan_pilihan" name="kegiatan_pilihan" class="w-full rounded-lg border border-gray-300 px-3 py-2">
                <option value="" @selected((string) $selectedKegiatanPilihan === '')>Pilih kegiatan</option>
                <option value="custom" @selected((string) $selectedKegiatanPilihan === 'custom')>Custom</option>
                @foreach ($kegiatanDisetujui as $kegiatan)
                    <option value="{{ $kegiatan->id }}"
                        @selected((string) $selectedKegiatanPilihan === (string) $kegiatan->id)>
                        {{ $kegiatan->nama_kegiatan }}
                    </option>
                @endforeach
            </select>
            @error('kegiatan_id') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div id="kegiatan_custom_container" class="{{ (string) $selectedKegiatanPilihan === 'custom' ? '' : 'hidden' }}">
            <label for="kegiatan_custom" class="mb-1 block text-sm font-medium text-gray-700">Nama kegiatan custom</label>
            <input id="kegiatan_custom" name="kegiatan_custom"
                   value="{{ old('kegiatan_custom', $iuran->kegiatan_custom) }}"
                   maxlength="150"
                   class="w-full rounded-lg border border-gray-300 px-3 py-2">
            @error('kegiatan_custom') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
        </div>

        <div class="flex justify-end gap-3 border-t border-gray-100 pt-4">
            <a href="{{ route('iuran.index') }}"
               class="rounded-lg border border-gray-300 px-4 py-2 text-sm text-gray-700 hover:bg-gray-50">
                Batal
            </a>
            <button type="submit"
                    class="rounded-lg bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-700">
                Simpan
            </button>
        </div>
    </form>
</div>

<script>
    const kegiatanPilihan = document.getElementById('kegiatan_pilihan');
    const kegiatanCustomContainer = document.getElementById('kegiatan_custom_container');
    const kegiatanCustomInput = document.getElementById('kegiatan_custom');
    const jenisIuran = document.getElementById('jenis_iuran');
    const nominalSampahContainer = document.getElementById('nominal_sampah_container');
    const nominalSampahInput = document.getElementById('nominal_per_bulan');
    const targetIuranContainer = document.getElementById('total_iuran')?.closest('div');
    const kegiatanContainer = kegiatanPilihan?.closest('div');

    function perbaruiPilihanKegiatan() {
        const sampahDipilih = jenisIuran.value === 'sampah';
        const customDipilih = jenisIuran.value === 'custom' || kegiatanPilihan.value === 'custom';
        kegiatanCustomContainer.classList.toggle('hidden', !customDipilih);
        kegiatanCustomInput.required = customDipilih;
        nominalSampahContainer.classList.toggle('hidden', !sampahDipilih);
        nominalSampahInput.required = sampahDipilih;
        targetIuranContainer?.classList.toggle('hidden', sampahDipilih);
        kegiatanContainer?.classList.toggle('hidden', sampahDipilih);
        if (sampahDipilih) {
            kegiatanPilihan.value = '';
        } else if (jenisIuran.value === 'custom') {
            kegiatanPilihan.value = 'custom';
        }
    }

    kegiatanPilihan.addEventListener('change', perbaruiPilihanKegiatan);
    jenisIuran.addEventListener('change', perbaruiPilihanKegiatan);
    perbaruiPilihanKegiatan();
</script>
@endsection
