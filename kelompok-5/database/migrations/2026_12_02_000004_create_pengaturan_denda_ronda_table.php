<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('pengaturan_denda_ronda', function (Blueprint $table) {
            $table->id();
            $table->unsignedBigInteger('nominal')->nullable();
            $table->timestamp('berlaku_sejak')->nullable();
            $table->foreignId('diubah_oleh')
                ->nullable()
                ->constrained('pengguna')
                ->nullOnDelete();
            $table->timestamps();
        });

        DB::table('pengaturan_denda_ronda')->insert([
            'id' => 1,
            'nominal' => null,
            'berlaku_sejak' => null,
            'diubah_oleh' => null,
            'created_at' => now(),
            'updated_at' => now(),
        ]);
    }

    public function down(): void
    {
        Schema::dropIfExists('pengaturan_denda_ronda');
    }
};
