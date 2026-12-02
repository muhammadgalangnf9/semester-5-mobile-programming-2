<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class CekRole
{
    private const ROLE_PJ_IURAN_ID = 4;

    private const ROLE_PJ_IURAN = 'warga_pj_iuran_dan_denda_ronda';

    private const ROLE_PJ_IURAN_LAMA = 'warga_pj_iuran';

    public function handle(
        Request $request,
        Closure $next,
        string ...$roles
    ): Response {
        $pengguna = $request->user();

        if (!$pengguna) {
            return response()->json([
                'success' => false,
                'message' => 'Silakan login terlebih dahulu.',
            ], 401);
        }

        $namaRole = $pengguna->namaRole();

        $rolePjIuranDiizinkan = (int) $pengguna->role_id === self::ROLE_PJ_IURAN_ID
            && (
                in_array(self::ROLE_PJ_IURAN, $roles, true)
                || in_array(self::ROLE_PJ_IURAN_LAMA, $roles, true)
            );

        if (!in_array($namaRole, $roles, true) && ! $rolePjIuranDiizinkan) {
            return response()->json([
                'success' => false,
                'message' => 'Anda tidak memiliki izin untuk mengakses fitur ini.',
            ], 403);
        }

        return $next($request);
    }
}
