<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class IuranSampahPembayaran extends Model
{
    protected $table = 'iuran_sampah_pembayaran';

    protected $fillable = [
        'iuran_id',
        'pengguna_id',
        'periode',
        'dibayar_pada',
    ];

    protected $casts = [
        'periode' => 'date',
        'dibayar_pada' => 'datetime',
    ];

    public function iuran(): BelongsTo
    {
        return $this->belongsTo(Iuran::class, 'iuran_id');
    }

    public function pengguna(): BelongsTo
    {
        return $this->belongsTo(Pengguna::class, 'pengguna_id');
    }
}
