@extends('layouts.app')

@section('title', 'Iuran - SIPEKAT')
@section('header', 'Iuran')

@section('content')
<div class="space-y-6">
    <div class="flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
        <div>
            <h2 class="text-xl font-bold text-gray-800">Daftar Iuran</h2>
            <p class="mt-1 text-sm text-gray-500">Target dan tujuan iuran warga.</p>
        </div>
        @if ($bolehKelola)
            <a href="{{ route('iuran.create') }}"
               class="rounded-lg bg-blue-600 px-4 py-2.5 text-sm font-medium text-white hover:bg-blue-700">
                Tambah Iuran
            </a>
        @endif
    </div>

    @if (session('success'))
        <div class="rounded-lg border border-green-200 bg-green-50 p-4 text-sm text-green-700">
            {{ session('success') }}
        </div>
    @endif

    @if ($bolehKelola && $kegiatanDisetujui->isNotEmpty())
        <section class="rounded-xl border border-blue-100 bg-blue-50 p-5">
            <h3 class="font-semibold text-blue-900">Kegiatan disetujui yang belum memiliki iuran</h3>
            <p class="mt-1 text-sm text-blue-700">Pilih kegiatan untuk menghubungkannya dengan iuran baru.</p>
            <ul class="mt-3 divide-y divide-blue-100">
                @foreach ($kegiatanDisetujui as $kegiatan)
                    <li class="flex flex-col gap-2 py-3 sm:flex-row sm:items-center sm:justify-between">
                        <span class="font-medium text-gray-800">{{ $kegiatan->nama_kegiatan }}</span>
                        <a href="{{ route('iuran.create', ['kegiatan_id' => $kegiatan->id]) }}"
                           class="text-sm font-medium text-blue-700 hover:underline">
                            Buat iuran untuk kegiatan ini
                        </a>
                    </li>
                @endforeach
            </ul>
        </section>
    @endif

    <div class="overflow-hidden rounded-xl border border-gray-200 bg-white shadow-sm">
        @forelse ($iurans as $iuran)
            <a href="{{ route('iuran.show', $iuran) }}"
               class="block border-b border-gray-100 p-5 last:border-0 hover:bg-gray-50">
                <div class="flex flex-col gap-3 sm:flex-row sm:items-start sm:justify-between">
                    <div>
                        <h3 class="font-semibold text-gray-900">{{ $iuran->nama_iuran }}</h3>
                        <p class="mt-1 text-sm text-gray-600">{{ $iuran->tujuan_iuran }}</p>
                        @if ($iuran->kegiatan || $iuran->kegiatan_custom)
                            <p class="mt-1 text-xs text-gray-500">
                                Kegiatan: {{ $iuran->kegiatan?->nama_kegiatan ?? $iuran->kegiatan_custom }}
                            </p>
                        @endif
                    </div>
                    <div class="text-sm sm:text-right">
                        <p class="font-semibold text-gray-900">
                            @if ($iuran->nominal_per_bulan !== null)
                                Rp {{ number_format($iuran->nominal_per_bulan, 0, ',', '.') }} / bulan
                            @else
                                {{ $iuran->total_iuran === null ? 'Belum ditentukan' : 'Rp ' . number_format($iuran->total_iuran, 0, ',', '.') }}
                            @endif
                        </p>
                        <p class="mt-1 text-gray-500">
                            Aktual: {{ $iuran->total_terkumpul === null ? 'Belum diinput' : 'Rp ' . number_format($iuran->total_terkumpul, 0, ',', '.') }}
                        </p>
                        <p class="mt-1 text-gray-500">{{ $iuran->gang }}</p>
                    </div>
                </div>
            </a>
        @empty
            <div class="p-8 text-center">
                <p class="font-medium text-gray-800">Belum ada iuran untuk ditampilkan.</p>
                <p class="mt-1 text-sm text-gray-500">Iuran untuk gang Anda atau semua gang akan muncul di sini.</p>
            </div>
        @endforelse
    </div>

    {{ $iurans->links() }}
</div>
@endsection
