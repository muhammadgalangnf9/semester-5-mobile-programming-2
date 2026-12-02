import 'api_service.dart';
import 'auth_service.dart';

class DendaRondaService {
  static const String _endpointPengelola = '/warga-pj-iuran/denda-ronda';

  static String _endpointDaftarUntukRole(String? role) {
    return switch (role) {
      'ketua_rt' => '/ketua-rt/denda-ronda',
      'warga_pj_kegiatan_dan_jadwal_ronda' => '/warga-pj/denda-ronda',
      'warga_biasa' => '/warga-biasa/denda-ronda',
      'warga_pj_iuran_dan_denda_ronda' ||
      'warga_pj_iuran' => _endpointPengelola,
      _ => throw Exception('Role pengguna tidak memiliki akses denda ronda.'),
    };
  }

  static Future<String> _getToken() async {
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      throw Exception('Token autentikasi tidak ditemukan.');
    }
    return token;
  }

  static Future<Map<String, dynamic>> getDendaRonda({
    String? role,
    int page = 1,
    String? nama,
    int? bulan,
    int? tahun,
  }) async {
    final rolePengguna = role ?? await AuthService.getRole();
    final endpoint = _endpointDaftarUntukRole(rolePengguna);
    final parameters = <String, String>{'page': page.toString()};
    if (nama != null && nama.trim().isNotEmpty) {
      parameters['nama'] = nama.trim();
    }
    if (bulan != null) parameters['bulan'] = bulan.toString();
    if (tahun != null) parameters['tahun'] = tahun.toString();
    final query = Uri(queryParameters: parameters).query;
    return ApiService.get('$endpoint?$query', token: await _getToken());
  }

  static Future<Map<String, dynamic>> getNominalDendaRonda() async {
    return ApiService.get(
      '$_endpointPengelola/nominal',
      token: await _getToken(),
    );
  }

  static Future<Map<String, dynamic>> simpanNominalDendaRonda(
    int nominal,
  ) async {
    return ApiService.put(
      '$_endpointPengelola/nominal',
      body: {'nominal': nominal},
      token: await _getToken(),
    );
  }

  static Future<Map<String, dynamic>> tandaiSudahBayar(int id) async {
    return ApiService.patch(
      '$_endpointPengelola/$id/sudah-bayar',
      token: await _getToken(),
    );
  }
}
