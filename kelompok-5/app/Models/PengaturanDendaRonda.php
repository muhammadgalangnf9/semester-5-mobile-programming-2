<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class PengaturanDendaRonda extends Model
{
    protected $table = 'pengaturan_denda_ronda';

    protected $fillable = [
        'nominal',
        'berlaku_sejak',
        'diubah_oleh',
    ];

    protected $casts = [
        'nominal' => 'integer',
        'berlaku_sejak' => 'datetime',
    ];
}
