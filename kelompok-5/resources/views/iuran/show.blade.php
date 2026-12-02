@extends('layouts.app')

@section('title', $iuran->nama_iuran . ' - Iuran')
@section('header', 'Detail Iuran')

@section('content')
<div class="mx-auto max-w-3xl space-y-5">
    @if (session('success'))
        <div class="rounded-lg border border-green-200 bg-green-50 p-4 text-sm text-green-700">
            {{ session('success') }}
        </div>
    @endif

    <section class="rounded-xl border border-gray-200 bg-white p-6 shadow-sm">
        <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
            <div>
                <h2 class="text-xl font-bold text-gray-900">{{ $iuran->nama_iuran }}</h2>
                <p class="mt-2 text-gray-600">{{ $iuran->tujuan_iuran }}</p>
            </div>
            @if ($bolehKelola)
                <a href="{{ route('iuran.edit', $iuran) }}"
                   class="rounded-lg border border-blue-200 px-4 py-2 text-sm font-medium text-blue-700 hover:bg-blue-50">
                    Edit
                </a>
            @endif
        </div>

        <dl class="mt-6 grid gap-5 border-t border-gray-100 pt-5 sm:grid-cols-2">
            @if ($iuran->nominal_per_bulan !== null)
                <div>
                    <dt class="text-sm text-gray-500">Nominal iuran sampah per bulan</dt>
                    <dd class="mt-1 text-lg font-semibold text-gray-900">
                        Rp {{ number_format($iuran->nominal_per_bulan, 0, ',', '.') }}
                    </dd>
                </div>
            @endif
            <div>
                <dt class="text-sm text-gray-500">Target total iuran</dt>
                <dd class="mt-1 text-lg font-semibold text-gray-900">
                    {{ $iuran->total_iuran === null ? 'Belum ditentukan' : 'Rp ' . number_format($iuran->total_iuran, 0, ',', '.') }}
                </dd>
            </div>
            @if ($bolehKelola && $iuran->total_terkumpul === null)
                <div class="sm:col-span-2 rounded-lg border border-blue-100 bg-blue-50 p-4">
                    <form action="{{ route('iuran.aktual', $iuran) }}" method="POST" class="space-y-3">
                        @csrf
                        @method('PATCH')
                        <div>
                            <label for="total_terkumpul" class="block text-sm font-medium text-gray-700">Masukkan aktual hasil iuran (Rp)</label>
                            <input id="total_terkumpul" name="total_terkumpul" type="number" min="0" step="1"
                                   value="{{ old('total_terkumpul') }}" required
                                   class="mt-1 w-full rounded-lg border border-gray-300 px-3 py-2">
                            @error('total_terkumpul') <p class="mt-1 text-sm text-red-600">{{ $message }}</p> @enderror
                        </div>
                        <button type="submit"
                                class="rounded-lg bg-blue-600 px-4 py-2 text-sm font-medium text-white hover:bg-blue-700">
                            Simpan aktual
                        </button>
                    </form>
                </div>
            @else
                <div>
                    <dt class="text-sm text-gray-500">Aktual hasil iuran</dt>
                    <dd class="mt-1 text-lg font-semibold text-gray-900">
                        {{ $iuran->total_terkumpul === null ? 'Belum diinput' : 'Rp ' . number_format($iuran->total_terkumpul, 0, ',', '.') }}
                    </dd>
                </div>
            @endif
            <div>
                <dt class="text-sm text-gray-500">Cakupan gang</dt>
                <dd class="mt-1 font-medium text-gray-900">{{ $iuran->gang }}</dd>
            </div>
            <div>
                <dt class="text-sm text-gray-500">Kegiatan terkait</dt>
                <dd class="mt-1 font-medium text-gray-900">
                    {{ $iuran->kegiatan?->nama_kegiatan ?? $iuran->kegiatan_custom ?? 'Tidak terkait kegiatan' }}
                </dd>
            </div>
            <div>
                <dt class="text-sm text-gray-500">Dibuat</dt>
                <dd class="mt-1 font-medium text-gray-900">{{ $iuran->created_at?->format('d M Y') }}</dd>
            </div>
        </dl>

        @if ($iuran->deskripsi)
            <div class="mt-6 border-t border-gray-100 pt-5">
                <h3 class="text-sm font-semibold text-gray-700">Deskripsi</h3>
                <p class="mt-2 whitespace-pre-line text-gray-600">{{ $iuran->deskripsi }}</p>
            </div>
        @endif
    </section>

    <a href="{{ route('iuran.index') }}" class="text-sm font-medium text-blue-700 hover:underline">
        Kembali ke daftar iuran
    </a>
</div>
@endsection
