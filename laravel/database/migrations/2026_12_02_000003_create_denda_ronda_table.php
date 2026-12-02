<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('denda_ronda', function (Blueprint $table) {
            $table->id();
            $table->foreignId('jadwal_ronda_id')
                ->constrained('jadwal_ronda')
                ->restrictOnDelete();
            $table->foreignId('pengguna_id')
                ->constrained('pengguna')
                ->restrictOnDelete();
            $table->foreignId('dibuat_oleh')
                ->constrained('pengguna')
                ->restrictOnDelete();
            $table->date('tanggal_denda');
            $table->unsignedBigInteger('nominal');
            $table->string('status', 20)->default('belum_bayar');
            $table->timestamp('dibayar_pada')->nullable();
            $table->timestamps();
            $table->unique(
                ['jadwal_ronda_id', 'pengguna_id', 'tanggal_denda'],
                'denda_ronda_peserta_tanggal_unique'
            );
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('denda_ronda');
    }
};
