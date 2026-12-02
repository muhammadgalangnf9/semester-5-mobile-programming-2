<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('iuran_sampah_pembayaran', function (Blueprint $table) {
            $table->id();
            $table->foreignId('iuran_id')
                ->constrained('iuran')
                ->cascadeOnDelete();
            $table->foreignId('pengguna_id')
                ->constrained('pengguna')
                ->restrictOnDelete();
            $table->date('periode');
            $table->timestamp('dibayar_pada')->nullable();
            $table->timestamps();
            $table->unique(
                ['iuran_id', 'pengguna_id', 'periode'],
                'iuran_sampah_pembayaran_unique'
            );
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('iuran_sampah_pembayaran');
    }
};
