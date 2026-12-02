import 'api_service.dart';
import 'auth_service.dart';

class IuranService {
  static const String _endpointKetuaRT = '/ketua-rt/iuran';
  static const String _endpointWargaPJ = '/warga-pj/iuran';
  static const String _endpointWargaBiasa = '/warga-biasa/iuran';
  static const String _endpointWargaPJIuran = '/warga-pj-iuran/iuran';

  static Future<String> _getToken() async {
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Token autentikasi tidak ditemukan.');
    }
    return token;
  }

  static String endpointBerdasarkanRole(String? role) {
    switch (role) {
      case 'ketua_rt':
        return _endpointKetuaRT;
      case 'warga_pj_kegiatan_dan_jadwal_ronda':
        return _endpointWargaPJ;
      case 'warga_pj_iuran_dan_denda_ronda':
        return _endpointWargaPJIuran;
      case 'warga_biasa':
      default:
        return _endpointWargaBiasa;
    }
  }

  static Future<Map<String, dynamic>> getIuran({
    String? role,
    int page = 1,
    String? search,
    int? bulan,
    int? tahun,
  }) async {
    final rolePengguna = role ?? await AuthService.getRole();
    final endpoint = endpointBerdasarkanRole(rolePengguna);
    final parameters = <String, String>{'page': page.toString()};
    if (search != null && search.trim().isNotEmpty) {
      parameters['search'] = search.trim();
    }
    if (bulan != null) parameters['bulan'] = bulan.toString();
    if (tahun != null) parameters['tahun'] = tahun.toString();
    final query = Uri(queryParameters: parameters).query;
    return ApiService.get('$endpoint?$query', token: await _getToken());
  }

  static Future<Map<String, dynamic>> getDetailIuran(
    int id, {
    String? role,
  }) async {
    final rolePengguna = role ?? await AuthService.getRole();
    final endpoint = endpointBerdasarkanRole(rolePengguna);
    return ApiService.get('$endpoint/$id', token: await _getToken());
  }

  static Future<Map<String, dynamic>> getOpsiIuran() async {
    return ApiService.get(
      '$_endpointWargaPJIuran/opsi',
      token: await _getToken(),
    );
  }

  static Future<Map<String, dynamic>> tambahIuran(
    Map<String, dynamic> data,
  ) async {
    return ApiService.post(
      _endpointWargaPJIuran,
      body: data,
      token: await _getToken(),
    );
  }

  static Future<Map<String, dynamic>> ubahIuran(
    int id,
    Map<String, dynamic> data,
  ) async {
    return ApiService.put(
      '$_endpointWargaPJIuran/$id',
      body: data,
      token: await _getToken(),
    );
  }

  static Future<Map<String, dynamic>> simpanAktual(
    int id,
    int totalTerkumpul,
  ) async {
    return ApiService.patch(
      '$_endpointWargaPJIuran/$id/aktual',
      body: {'total_terkumpul': totalTerkumpul},
      token: await _getToken(),
    );
  }

  static Future<Map<String, dynamic>> getPembayaranSampah(int id) async {
    return ApiService.get(
      '$_endpointWargaPJIuran/$id/sampah-pembayaran',
      token: await _getToken(),
    );
  }

  static Future<Map<String, dynamic>> ubahPembayaranSampah({
    required int iuranId,
    required int penggunaId,
    required String periode,
    required bool dibayar,
  }) async {
    return ApiService.patch(
      '$_endpointWargaPJIuran/$iuranId/sampah-pembayaran',
      body: {'pengguna_id': penggunaId, 'periode': periode, 'dibayar': dibayar},
      token: await _getToken(),
    );
  }
}
