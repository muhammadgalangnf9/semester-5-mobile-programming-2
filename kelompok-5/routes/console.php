<?php

use App\Models\PengaturanDendaRonda;
use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('denda-ronda:generate')
    ->everyMinute()
    ->withoutOverlapping()
    ->when(fn () => PengaturanDendaRonda::query()
        ->whereNotNull('nominal')
        ->whereNotNull('berlaku_sejak')
        ->exists());
