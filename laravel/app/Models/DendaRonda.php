<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DendaRonda extends Model
{
    protected $table = 'denda_ronda';

    protected $fillable = [
        'jadwal_ronda_id',
        'pengguna_id',
        'dibuat_oleh',
        'tanggal_denda',
        'nominal',
        'status',
        'dibayar_pada',
    ];

    protected $casts = [
        'tanggal_denda' => 'date',
        'nominal' => 'integer',
        'dibayar_pada' => 'datetime',
    ];

    public function jadwalRonda(): BelongsTo
    {
        return $this->belongsTo(JadwalRonda::class, 'jadwal_ronda_id');
    }

    public function pengguna(): BelongsTo
    {
        return $this->belongsTo(Pengguna::class, 'pengguna_id');
    }

    public function pembuat(): BelongsTo
    {
        return $this->belongsTo(Pengguna::class, 'dibuat_oleh');
    }
}
