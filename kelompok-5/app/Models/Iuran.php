<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Iuran extends Model
{
    protected $table = 'iuran';

    protected $fillable = [
        'kegiatan_id',
        'kegiatan_custom',
        'jenis_iuran',
        'nominal_per_bulan',
        'tahun',
        'nama_iuran',
        'deskripsi',
        'tujuan_iuran',
        'total_iuran',
        'total_terkumpul',
        'gang',
    ];

    protected $casts = [
        'total_iuran' => 'integer',
        'total_terkumpul' => 'integer',
        'nominal_per_bulan' => 'integer',
        'tahun' => 'integer',
    ];

    public function kegiatan(): BelongsTo
    {
        return $this->belongsTo(Kegiatan::class, 'kegiatan_id');
    }
}
