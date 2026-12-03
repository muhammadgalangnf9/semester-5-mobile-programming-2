<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('denda_ronda_diproses')) {
            return;
        }

        Schema::create('denda_ronda_diproses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('jadwal_ronda_id')
                ->constrained('jadwal_ronda')
                ->cascadeOnDelete();
            $table->date('tanggal_jadwal');
            $table->timestamp('diproses_pada');
            $table->timestamps();
            $table->unique(
                ['jadwal_ronda_id', 'tanggal_jadwal'],
                'denda_ronda_diproses_jadwal_tanggal_unique'
            );
        });
    }

    public function down(): void
    {
        // Keep this repair irreversible so rollback cannot drop a pre-existing table.
    }
};
