import 'package:flutter/material.dart';

import '../../core/services/jadwal_ronda_service.dart';
import '../../layouts/main_layout.dart';

class RiwayatKehadiranScreen extends StatelessWidget {
  final Map<String, dynamic> pengguna;
  final String role;

  const RiwayatKehadiranScreen({
    super.key,
    required this.pengguna,
    required this.role,
  });

  bool get _bolehPantauPeserta =>
      role == 'ketua_rt' || role == 'warga_pj_kegiatan_dan_jadwal_ronda';

  @override
  Widget build(BuildContext context) {
    final isi = _bolehPantauPeserta
        ? DefaultTabController(
            length: 2,
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'Riwayat Saya'),
                    Tab(text: 'Semua Peserta'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _DaftarRiwayatKehadiran(pantauPeserta: false),
                      _DaftarRiwayatKehadiran(pantauPeserta: true),
                    ],
                  ),
                ),
              ],
            ),
          )
        : const _DaftarRiwayatKehadiran(pantauPeserta: false);

    return MainLayout(
      title: 'Riwayat Kehadiran',
      selectedMenu: 'Jadwal Ronda',
      pengguna: pengguna,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Riwayat Kehadiran',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: MainLayout.textColor,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Catatan kehadiran ronda berdasarkan hasil scan QR.',
              style: TextStyle(fontSize: 13, color: MainLayout.mutedColor),
            ),
            const SizedBox(height: 12),
            Expanded(child: isi),
          ],
        ),
      ),
    );
  }
}

class _DaftarRiwayatKehadiran extends StatefulWidget {
  final bool pantauPeserta;

  const _DaftarRiwayatKehadiran({required this.pantauPeserta});

  @override
  State<_DaftarRiwayatKehadiran> createState() =>
      _DaftarRiwayatKehadiranState();
}

class _DaftarRiwayatKehadiranState extends State<_DaftarRiwayatKehadiran> {
  final List<Map<String, dynamic>> _riwayat = [];
  bool _sedangMemuat = true;
  bool _sedangMemuatLainnya = false;
  String? _pesanError;
  int _halaman = 1;
  int _halamanTerakhir = 1;

  @override
  void initState() {
    super.initState();
    _muatRiwayat(reset: true);
  }

  Future<void> _muatRiwayat({bool reset = false}) async {
    if (_sedangMemuatLainnya || (!reset && _halaman >= _halamanTerakhir)) {
      return;
    }

    final halamanDiminta = reset ? 1 : _halaman + 1;
    setState(() {
      if (reset) {
        _sedangMemuat = true;
        _pesanError = null;
      } else {
        _sedangMemuatLainnya = true;
      }
    });

    try {
      final response = widget.pantauPeserta
          ? await JadwalRondaService.getRiwayatKehadiranPeserta(
              page: halamanDiminta,
            )
          : await JadwalRondaService.getRiwayatKehadiran(page: halamanDiminta);
      final data = response['data'];
      final meta = response['meta'];
      if (data is! List || meta is! Map) {
        throw Exception('Format riwayat kehadiran tidak valid.');
      }
      if (data.any((item) => item is! Map)) {
        throw Exception('Data riwayat kehadiran tidak valid.');
      }

      final items = data
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final halamanAktif = int.tryParse('${meta['current_page']}');
      final halamanTerakhir = int.tryParse('${meta['last_page']}');
      if (halamanAktif == null || halamanTerakhir == null) {
        throw Exception('Informasi halaman riwayat kehadiran tidak valid.');
      }
      if (!mounted) return;

      setState(() {
        if (reset) _riwayat.clear();
        _riwayat.addAll(items);
        _halaman = halamanAktif;
        _halamanTerakhir = halamanTerakhir;
        _pesanError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _pesanError = error.toString());
    } finally {
      if (mounted) {
        setState(() {
          _sedangMemuat = false;
          _sedangMemuatLainnya = false;
        });
      }
    }
  }

  String _formatHari(dynamic hari) {
    if (hari is List) return hari.join(', ');
    if (hari == null || hari.toString().isEmpty) return 'Jadwal ronda';
    return hari.toString();
  }

  String _formatWaktu(dynamic waktu) {
    if (waktu == null || waktu.toString().length < 5) return '--:--';
    return waktu.toString().substring(0, 5);
  }

  @override
  Widget build(BuildContext context) {
    if (_sedangMemuat && _riwayat.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_pesanError != null && _riwayat.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _pesanError!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.red),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => _muatRiwayat(reset: true),
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      );
    }

    final adaLagi = _halaman < _halamanTerakhir;
    return RefreshIndicator(
      onRefresh: () => _muatRiwayat(reset: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: _riwayat.isEmpty ? 1 : _riwayat.length + (adaLagi ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (_riwayat.isEmpty) {
            return const SizedBox(
              height: 180,
              child: Center(child: Text('Belum ada riwayat kehadiran.')),
            );
          }

          if (index >= _riwayat.length) {
            if (_pesanError != null) {
              return Center(
                child: TextButton(
                  onPressed: () => _muatRiwayat(),
                  child: const Text('Gagal memuat. Coba lagi'),
                ),
              );
            }
            return Center(
              child: TextButton(
                onPressed: _sedangMemuatLainnya ? null : () => _muatRiwayat(),
                child: Text(
                  _sedangMemuatLainnya ? 'Memuat...' : 'Muat riwayat lainnya',
                ),
              ),
            );
          }

          return _kartuRiwayat(_riwayat[index]);
        },
      ),
    );
  }

  Widget _kartuRiwayat(Map<String, dynamic> item) {
    final jadwal = item['jadwal_ronda'] is Map
        ? Map<String, dynamic>.from(item['jadwal_ronda'] as Map)
        : <String, dynamic>{};
    final peserta = item['pengguna'] is Map
        ? Map<String, dynamic>.from(item['pengguna'] as Map)
        : <String, dynamic>{};
    final tanggal = item['tanggal']?.toString() ?? '-';
    final waktuScan = item['waktu_scan']?.toString() ?? '-';
    final nama = peserta['nama']?.toString() ?? 'Peserta';
    final lokasi = jadwal['gang']?.toString() ?? '-';
    final jadwalWaktu =
        '${_formatWaktu(jadwal['waktu_mulai'])} - '
        '${_formatWaktu(jadwal['waktu_selesai'])}';

    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.pantauPeserta ? nama : _formatHari(jadwal['hari']),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: MainLayout.textColor,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Hadir',
                    style: TextStyle(
                      color: Colors.green.shade800,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (widget.pantauPeserta)
              Text(
                '$lokasi${peserta['blok'] == null ? '' : ' • Blok ${peserta['blok']}'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: MainLayout.mutedColor,
                ),
              ),
            Text(
              '${_formatHari(jadwal['hari'])} • $jadwalWaktu • $lokasi',
              style: const TextStyle(
                fontSize: 12,
                color: MainLayout.mutedColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Tanggal $tanggal • Scan pukul $waktuScan',
              style: const TextStyle(
                fontSize: 12,
                color: MainLayout.mutedColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
