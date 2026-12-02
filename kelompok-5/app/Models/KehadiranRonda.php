<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class KehadiranRonda extends Model
{
    protected $table = 'kehadiran_ronda';

    protected $fillable = [
        'jadwal_ronda_id',
        'pengguna_id',
        'tanggal',
        'waktu_scan',
    ];

    protected $casts = [
        'tanggal' => 'date',
        'waktu_scan' => 'datetime',
    ];

    public function jadwalRonda(): BelongsTo
    {
        return $this->belongsTo(JadwalRonda::class, 'jadwal_ronda_id');
    }

    public function pengguna(): BelongsTo
    {
        return $this->belongsTo(Pengguna::class, 'pengguna_id');
    }
}
