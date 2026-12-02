<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('iuran', function (Blueprint $table) {
            $table->id();
            $table->foreignId('kegiatan_id')
                ->nullable()
                ->unique()
                ->constrained('kegiatan')
                ->nullOnDelete();
            $table->string('nama_iuran', 150);
            $table->text('deskripsi')->nullable();
            $table->string('tujuan_iuran', 255);
            $table->unsignedBigInteger('total_iuran');
            $table->string('gang', 50);
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('iuran');
    }
};
