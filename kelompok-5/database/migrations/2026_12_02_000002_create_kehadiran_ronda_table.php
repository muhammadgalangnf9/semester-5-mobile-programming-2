<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('kehadiran_ronda', function (Blueprint $table) {
            $table->id();
            $table->foreignId('jadwal_ronda_id')
                ->constrained('jadwal_ronda')
                ->cascadeOnDelete();
            $table->foreignId('pengguna_id')
                ->constrained('pengguna')
                ->cascadeOnDelete();
            $table->date('tanggal');
            $table->timestamp('waktu_scan');
            $table->timestamps();
            $table->unique(
                ['jadwal_ronda_id', 'pengguna_id', 'tanggal'],
                'kehadiran_ronda_peserta_tanggal_unique'
            );
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('kehadiran_ronda');
    }
};
