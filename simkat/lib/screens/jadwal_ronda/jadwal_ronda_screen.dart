import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/jadwal_ronda_service.dart';
import '../../layouts/main_layout.dart';
import 'detail_jadwal_ronda_screen.dart';
import 'form_jadwal_ronda_screen.dart';
import 'qr_jadwal_ronda_dialog.dart';
import 'riwayat_kehadiran_screen.dart';
import 'scan_ronda_screen.dart';

class JadwalRondaScreen extends StatefulWidget {
  final Map<String, dynamic> pengguna;

  const JadwalRondaScreen({super.key, required this.pengguna});

  @override
  State<JadwalRondaScreen> createState() => _JadwalRondaScreenState();
}

class _JadwalRondaScreenState extends State<JadwalRondaScreen> {
  static const String _semuaGang = 'Semua Gang';
  static const String _semuaHari = 'Semua Hari';

  static const List<String> _daftarHari = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  static const List<String> _gangStandar = [
    'Gang E6',
    'Gang E4/E5',
    'Gang E2/E3',
    'Gang C16/E1',
  ];

  List<dynamic> daftarJadwal = [];
  List<String> _daftarGangFilter = [_semuaGang];

  bool sedangMemuat = true;
  String? pesanError;
  bool _sedangMemuatStatusOtomatis = false;
  Timer? _timerStatusOtomatis;

  int halamanSekarang = 1;
  int halamanTerakhir = 1;
  int totalJadwal = 0;

  String _roleAktual = '';
  String _filterGang = _semuaGang;
  String _filterHari = _semuaHari;

  bool get bolehKelola => _roleAktual == 'warga_pj_kegiatan_dan_jadwal_ronda';

  @override
  void initState() {
    super.initState();

    _ambilDataJadwal();

    _timerStatusOtomatis = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted || sedangMemuat || _sedangMemuatStatusOtomatis) return;

      _sedangMemuatStatusOtomatis = true;

      _ambilDataJadwal(
        halaman: halamanSekarang,
        tampilkanMemuat: false,
        muatProfil: false,
      ).whenComplete(() {
        _sedangMemuatStatusOtomatis = false;
      });
    });
  }

  @override
  void dispose() {
    _timerStatusOtomatis?.cancel();
    super.dispose();
  }

  // =========================================================
  // AMBIL DATA
  // =========================================================

  Future<void> _ambilDataJadwal({
    int halaman = 1,
    bool tampilkanMemuat = true,
    bool muatProfil = true,
  }) async {
    if (!mounted) return;

    setState(() {
      if (tampilkanMemuat) sedangMemuat = true;
      pesanError = null;
    });

    try {
      if (muatProfil || _roleAktual.isEmpty) {
        final profil = await AuthService.getProfil();
        final role = profil['role']?.toString();

        if (role == null || role.isEmpty) {
          throw Exception('Role pengguna tidak ditemukan.');
        }

        if (!mounted) return;

        setState(() => _roleAktual = role);
      }

      final response = bolehKelola
          ? await JadwalRondaService.getJadwalRondaKelola(
              page: halaman,
              gang: _filterGang,
              hari: _filterHari,
            )
          : await JadwalRondaService.getJadwalRonda(
              role: _roleAktual,
              page: halaman,
            );

      if (!mounted) return;

      final data = response['data'];
      final meta = response['meta'];
      final opsiGang = response['opsi_gang'];

      final daftarGang = <String>{
        ..._gangStandar,
        if (opsiGang is List)
          ...opsiGang
              .map((item) => item.toString())
              .where((nama) => nama.isNotEmpty && nama != _semuaGang),
      }.toList()..sort();

      setState(() {
        daftarJadwal = data is List ? data : [];

        if (bolehKelola) {
          _daftarGangFilter = [_semuaGang, ...daftarGang];

          if (!_daftarGangFilter.contains(_filterGang)) {
            _filterGang = _semuaGang;
          }
        }

        if (meta is Map) {
          halamanSekarang = int.tryParse('${meta['current_page']}') ?? 1;
          halamanTerakhir = int.tryParse('${meta['last_page']}') ?? 1;
          totalJadwal = int.tryParse('${meta['total']}') ?? 0;
        } else {
          halamanSekarang = 1;
          halamanTerakhir = 1;
          totalJadwal = daftarJadwal.length;
        }

        sedangMemuat = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        sedangMemuat = false;
        pesanError = e.toString();
      });
    }
  }

  // =========================================================
  // FORMAT DATA
  // =========================================================

  String _formatHari(dynamic hari) {
    if (hari is List) return hari.join(', ');

    if (hari == null || hari.toString().isEmpty) {
      return '-';
    }

    return hari.toString();
  }

  String _formatWaktu(dynamic waktu) {
    if (waktu == null || waktu.toString().isEmpty) {
      return '-';
    }

    final nilai = waktu.toString();

    if (nilai.length >= 5) {
      return nilai.substring(0, 5);
    }

    return nilai;
  }

  int _jumlahPeserta(dynamic peserta) {
    return peserta is List ? peserta.length : 0;
  }

  Future<void> _bagikanKeWhatsApp(Map<String, dynamic> jadwal) async {
    final hari = _formatHari(jadwal['hari']);
    final waktu =
        '${_formatWaktu(jadwal['waktu_mulai'])} - '
        '${_formatWaktu(jadwal['waktu_selesai'])}';
    final gang = jadwal['gang']?.toString().trim() ?? '-';
    final keterangan = jadwal['keterangan']?.toString().trim() ?? '';
    final pesertaData = jadwal['peserta'];
    final peserta = pesertaData is List ? pesertaData : <dynamic>[];
    final daftarPeserta = peserta
        .asMap()
        .entries
        .map((entry) {
          final item = entry.value;
          if (item is! Map) return '- Peserta ${entry.key + 1}';

          final nama = item['nama']?.toString().trim();
          final blok = item['blok']?.toString().trim();
          final labelNama = nama == null || nama.isEmpty
              ? 'Peserta ${entry.key + 1}'
              : nama;
          return '- $labelNama${blok == null || blok.isEmpty ? '' : ' (Blok $blok)'}';
        })
        .join('\n');
    final pesan = [
      'Jadwal Ronda RT',
      '',
      'Hari: $hari',
      'Waktu: $waktu',
      'Lokasi: $gang',
      'Peserta:',
      if (daftarPeserta.isEmpty) '- Belum ada peserta yang tercatat.',
      if (daftarPeserta.isNotEmpty) daftarPeserta,
      if (keterangan.isNotEmpty) 'Keterangan: $keterangan',
    ].join('\n');

    final uri = Uri.https('wa.me', '/', {'text': pesan});

    try {
      final berhasilDibuka = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!berhasilDibuka && mounted) {
        _tampilkanPesanBerbagi('Tidak dapat membuka WhatsApp.', error: true);
      }
    } on MissingPluginException {
      if (!mounted) return;

      _tampilkanPesanBerbagi(
        'Plugin WhatsApp belum aktif. Hentikan lalu jalankan ulang aplikasi.',
        error: true,
      );
    } catch (e) {
      if (!mounted) return;

      _tampilkanPesanBerbagi(
        'Gagal membuka WhatsApp: ${e.toString()}',
        error: true,
      );
    }
  }

  void _tampilkanPesanBerbagi(String pesan, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: error ? Colors.red : null,
      ),
    );
  }

  // =========================================================
  // NAVIGASI
  // =========================================================

  Future<void> _bukaDetail(dynamic id) async {
    final jadwalId = int.tryParse(id.toString());

    if (jadwalId == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DetailJadwalRondaScreen(jadwalId: jadwalId, role: _roleAktual),
      ),
    );
  }

  Future<void> _bukaForm({Map<String, dynamic>? jadwal}) async {
    final tersimpan = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => FormJadwalRondaScreen(jadwal: jadwal)),
    );

    if (tersimpan == true && mounted) {
      await _ambilDataJadwal(halaman: halamanSekarang);
    }
  }

  Future<void> _bukaScanner() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScanRondaScreen()),
    );

    if (mounted) {
      await _ambilDataJadwal(halaman: halamanSekarang);
    }
  }

  Future<void> _bukaRiwayatKehadiran() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => RiwayatKehadiranScreen(
          pengguna: widget.pengguna,
          role: _roleAktual,
        ),
      ),
    );
  }

  Future<void> _tampilkanQr(dynamic id) async {
    final jadwalId = int.tryParse(id?.toString() ?? '');

    if (jadwalId == null) return;

    await showDialog<void>(
      context: context,
      builder: (_) => QrJadwalRondaDialog(jadwalId: jadwalId),
    );
  }

  // =========================================================
  // UBAH STATUS
  // =========================================================

  Future<void> _ubahStatus(Map<String, dynamic> jadwal) async {
    final id = int.tryParse(jadwal['id']?.toString() ?? '');

    if (id == null) return;

    final statusLama = jadwal['status']?.toString() ?? 'aktif';
    final statusBaru = statusLama == 'aktif' ? 'nonaktif' : 'aktif';

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          statusBaru == 'aktif'
              ? 'Aktifkan jadwal ronda?'
              : 'Nonaktifkan jadwal ronda?',
        ),
        content: Text(
          statusBaru == 'aktif'
              ? 'Jadwal akan ditampilkan kembali kepada warga.'
              : 'Jadwal tidak akan ditampilkan kepada warga.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(statusBaru == 'aktif' ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );

    if (konfirmasi != true) return;

    try {
      await JadwalRondaService.ubahStatusJadwalRonda(id, statusBaru);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            statusBaru == 'aktif'
                ? 'Jadwal ronda berhasil diaktifkan.'
                : 'Jadwal ronda berhasil dinonaktifkan.',
          ),
        ),
      );

      await _ambilDataJadwal(halaman: halamanSekarang);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // =========================================================
  // FILTER
  // =========================================================

  Widget _buildFilter() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final vertikal = constraints.maxWidth < 400;

            final filterGang = DropdownButtonFormField<String>(
              initialValue: _filterGang,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Filter Gang',
                prefixIcon: Icon(Icons.location_on_outlined, size: 19),
                border: OutlineInputBorder(),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
              ),
              items: _daftarGangFilter
                  .map(
                    (gang) => DropdownMenuItem(
                      value: gang,
                      child: Text(
                        gang,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: sedangMemuat
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() => _filterGang = value);

                      _ambilDataJadwal(halaman: 1);
                    },
            );

            final filterHari = DropdownButtonFormField<String>(
              initialValue: _filterHari,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Filter Hari',
                prefixIcon: Icon(Icons.calendar_today_outlined, size: 19),
                border: OutlineInputBorder(),
                isDense: true,
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
              ),
              items: [
                const DropdownMenuItem(
                  value: _semuaHari,
                  child: Text(_semuaHari, style: TextStyle(fontSize: 13)),
                ),
                ..._daftarHari.map(
                  (hari) => DropdownMenuItem(
                    value: hari,
                    child: Text(hari, style: const TextStyle(fontSize: 13)),
                  ),
                ),
              ],
              onChanged: sedangMemuat
                  ? null
                  : (value) {
                      if (value == null) return;

                      setState(() => _filterHari = value);

                      _ambilDataJadwal(halaman: 1);
                    },
            );

            if (vertikal) {
              return Column(
                children: [filterGang, const SizedBox(height: 9), filterHari],
              );
            }

            return Row(
              children: [
                Expanded(child: filterGang),
                const SizedBox(width: 10),
                Expanded(child: filterHari),
              ],
            );
          },
        ),
      ),
    );
  }

  // =========================================================
  // HALAMAN UTAMA
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return MainLayout(
      title: 'Jadwal Ronda',
      selectedMenu: 'Jadwal Ronda',
      pengguna: widget.pengguna,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final lebar = constraints.maxWidth;
          final padding = lebar < 600
              ? 12.0
              : lebar < 1000
              ? 18.0
              : 24.0;

          return Padding(
            padding: EdgeInsets.all(padding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 12),
                _buildRingkasan(),
                if (bolehKelola) ...[
                  const SizedBox(height: 12),
                  _buildFilter(),
                ],
                const SizedBox(height: 12),
                Expanded(child: _buildDaftarJadwal()),
                if (!sedangMemuat &&
                    pesanError == null &&
                    daftarJadwal.isNotEmpty)
                  _buildPagination(),
              ],
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final kecil = constraints.maxWidth < 420;

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Daftar Jadwal Ronda',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: MainLayout.textColor,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Informasi jadwal pelaksanaan ronda lingkungan RT.',
                    style: TextStyle(
                      fontSize: 11,
                      color: MainLayout.mutedColor,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            _buildHeaderAction(
              icon: Icons.qr_code_scanner,
              tooltip: 'Scan QR ronda',
              onPressed: _bukaScanner,
              kecil: kecil,
            ),
            _buildHeaderAction(
              icon: Icons.history,
              tooltip: 'Riwayat kehadiran',
              onPressed: _bukaRiwayatKehadiran,
              kecil: kecil,
            ),
            if (bolehKelola)
              IconButton.filled(
                tooltip: 'Tambah Jadwal Ronda',
                onPressed: () => _bukaForm(),
                icon: const Icon(Icons.add, size: 20),
                visualDensity: VisualDensity.compact,
                style: IconButton.styleFrom(
                  minimumSize: const Size(36, 36),
                  maximumSize: const Size(36, 36),
                  padding: EdgeInsets.zero,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildHeaderAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
    required bool kecil,
  }) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, color: MainLayout.primaryColor, size: 21),
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      padding: EdgeInsets.zero,
    );
  }

  // =========================================================
  // RINGKASAN
  // =========================================================

  Widget _buildRingkasan() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: MainLayout.primaryColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.calendar_month_outlined,
              color: Colors.white,
              size: 21,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total Jadwal',
                  style: TextStyle(color: Colors.white70, fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  sedangMemuat ? '-' : '$totalJadwal Jadwal',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.event_available_outlined,
            color: Colors.white70,
            size: 23,
          ),
        ],
      ),
    );
  }

  // =========================================================
  // DAFTAR JADWAL
  // =========================================================

  Widget _buildDaftarJadwal() {
    if (sedangMemuat) {
      return const Center(child: CircularProgressIndicator());
    }

    if (pesanError != null) {
      return _buildError();
    }

    if (daftarJadwal.isEmpty) {
      return _buildKosong();
    }

    return RefreshIndicator(
      onRefresh: () => _ambilDataJadwal(halaman: halamanSekarang),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 8),
        itemCount: daftarJadwal.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final jadwal = daftarJadwal[index];

          return _buildKartuJadwal(jadwal);
        },
      ),
    );
  }

  // =========================================================
  // KARTU JADWAL
  // =========================================================

  Widget _buildKartuJadwal(Map<String, dynamic> jadwal) {
    final hari = _formatHari(jadwal['hari']);
    final waktuMulai = _formatWaktu(jadwal['waktu_mulai']);
    final waktuSelesai = _formatWaktu(jadwal['waktu_selesai']);
    final gang = jadwal['gang']?.toString() ?? '-';

    final jumlahPeserta = _jumlahPeserta(jadwal['peserta']);
    final status = jadwal['status']?.toString() ?? 'aktif';
    final statusKehadiran = jadwal['status_kehadiran_anda']?.toString();

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.calendar_month_outlined,
                  color: MainLayout.primaryColor,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 7,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          hari,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: MainLayout.textColor,
                          ),
                        ),
                        if (statusKehadiran != null &&
                            (statusKehadiran == 'hadir' ||
                                statusKehadiran == 'belum_hadir' ||
                                statusKehadiran == 'tidak_hadir'))
                          _buildBadgeKehadiran(statusKehadiran),
                      ],
                    ),
                    if (bolehKelola) ...[
                      const SizedBox(height: 4),
                      _buildBadgeStatusJadwal(status),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 7,
            children: [
              _buildInfoJadwal(
                Icons.access_time,
                '$waktuMulai - $waktuSelesai',
              ),
              _buildInfoJadwal(Icons.location_on_outlined, gang),
              _buildInfoJadwal(Icons.people_outline, '$jumlahPeserta peserta'),
            ],
          ),
          const SizedBox(height: 9),
          const Divider(height: 1, color: Color(0xFFE2E8F0)),
          const SizedBox(height: 5),
          _buildAksiJadwal(jadwal, status),
        ],
      ),
    );
  }

  Widget _buildInfoJadwal(IconData icon, String teks) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: MainLayout.mutedColor),
        const SizedBox(width: 4),
        Text(
          teks,
          style: const TextStyle(fontSize: 11, color: MainLayout.mutedColor),
        ),
      ],
    );
  }

  Widget _buildBadgeKehadiran(String status) {
    final hadir = status == 'hadir';
    final tidakHadir = status == 'tidak_hadir';

    final warnaLatar = hadir
        ? const Color(0xFFDCFCE7)
        : tidakHadir
        ? const Color(0xFFFEE2E2)
        : const Color(0xFFFEF3C7);

    final warnaTeks = hadir
        ? Colors.green.shade800
        : tidakHadir
        ? Colors.red.shade800
        : Colors.amber.shade900;

    final label = hadir
        ? 'Hadir'
        : tidakHadir
        ? 'Tidak hadir'
        : 'Belum hadir';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: warnaLatar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: warnaTeks,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildBadgeStatusJadwal(String status) {
    final aktif = status == 'aktif';

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          aktif ? Icons.circle : Icons.circle_outlined,
          size: 8,
          color: aktif ? Colors.green.shade700 : Colors.grey.shade600,
        ),
        const SizedBox(width: 5),
        Text(
          aktif ? 'Aktif' : 'Nonaktif',
          style: TextStyle(
            color: aktif ? Colors.green.shade700 : Colors.grey.shade700,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // TOMBOL AKSI KARTU
  // =========================================================

  Widget _buildAksiJadwal(Map<String, dynamic> jadwal, String status) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final kecil = constraints.maxWidth < 370;

        final aksi = <Widget>[];

        if (bolehKelola && status == 'aktif') {
          aksi.add(
            _buildTombolAksi(
              icon: Icons.qr_code_2,
              label: 'QR',
              tooltip: 'Tampilkan QR dinamis',
              onPressed: () => _tampilkanQr(jadwal['id']),
              warna: MainLayout.primaryColor,
            ),
          );
        }

        aksi.add(
          _buildTombolAksi(
            icon: Icons.visibility_outlined,
            label: 'Detail',
            tooltip: 'Lihat detail',
            onPressed: () => _bukaDetail(jadwal['id']),
            warna: MainLayout.primaryColor,
          ),
        );

        if (status == 'aktif') {
          aksi.add(
            _buildTombolAksi(
              icon: Icons.chat_outlined,
              label: 'WhatsApp',
              tooltip: 'Bagikan jadwal via WhatsApp',
              onPressed: () => _bagikanKeWhatsApp(jadwal),
              warna: const Color(0xFF25D366),
            ),
          );
        }

        if (bolehKelola) {
          aksi.add(
            _buildTombolAksi(
              icon: Icons.edit_outlined,
              label: 'Edit',
              tooltip: 'Edit jadwal',
              onPressed: () =>
                  _bukaForm(jadwal: Map<String, dynamic>.from(jadwal)),
              warna: MainLayout.primaryColor,
            ),
          );

          aksi.add(
            _buildTombolAksi(
              icon: status == 'aktif'
                  ? Icons.block_outlined
                  : Icons.check_circle_outline,
              label: status == 'aktif' ? 'Nonaktifkan' : 'Aktifkan',
              tooltip: status == 'aktif'
                  ? 'Nonaktifkan jadwal'
                  : 'Aktifkan jadwal',
              onPressed: () => _ubahStatus(Map<String, dynamic>.from(jadwal)),
              warna: status == 'aktif'
                  ? Colors.red.shade700
                  : Colors.green.shade700,
            ),
          );
        }

        if (kecil) {
          return Wrap(spacing: 5, runSpacing: 3, children: aksi);
        }

        return Row(
          children: [
            for (int i = 0; i < aksi.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              aksi[i],
            ],
          ],
        );
      },
    );
  }

  Widget _buildTombolAksi({
    required IconData icon,
    required String label,
    required String tooltip,
    required VoidCallback onPressed,
    required Color warna,
  }) {
    return Tooltip(
      message: tooltip,
      child: TextButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 15),
        label: Text(label, style: const TextStyle(fontSize: 11)),
        style: TextButton.styleFrom(
          foregroundColor: warna,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          minimumSize: const Size(0, 30),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  // =========================================================
  // KOSONG
  // =========================================================

  Widget _buildKosong() {
    return RefreshIndicator(
      onRefresh: () => _ambilDataJadwal(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(height: 85),
          Icon(
            Icons.calendar_month_outlined,
            size: 48,
            color: Color(0xFF94A3B8),
          ),
          SizedBox(height: 10),
          Center(
            child: Text(
              'Belum ada jadwal ronda aktif.',
              style: TextStyle(color: MainLayout.mutedColor, fontSize: 13),
            ),
          ),
          SizedBox(height: 5),
          Center(
            child: Text(
              'Tarik ke bawah untuk memuat ulang.',
              style: TextStyle(color: MainLayout.mutedColor, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // ERROR
  // =========================================================

  Widget _buildError() {
    return Center(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 42,
                color: MainLayout.dangerColor,
              ),
              const SizedBox(height: 10),
              const Text(
                'Gagal mengambil data jadwal ronda.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: MainLayout.textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                pesanError ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 11,
                  color: MainLayout.mutedColor,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => _ambilDataJadwal(halaman: halamanSekarang),
                icon: const Icon(Icons.refresh, size: 17),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // PAGINATION
  // =========================================================

  Widget _buildPagination() {
    return Padding(
      padding: const EdgeInsets.only(top: 9),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          OutlinedButton.icon(
            onPressed: halamanSekarang > 1
                ? () => _ambilDataJadwal(halaman: halamanSekarang - 1)
                : null,
            icon: const Icon(Icons.chevron_left, size: 17),
            label: const Text('Sebelumnya', style: TextStyle(fontSize: 11)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              minimumSize: const Size(0, 34),
              visualDensity: VisualDensity.compact,
            ),
          ),
          Text(
            '$halamanSekarang / $halamanTerakhir',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: MainLayout.textColor,
            ),
          ),
          OutlinedButton.icon(
            onPressed: halamanSekarang < halamanTerakhir
                ? () => _ambilDataJadwal(halaman: halamanSekarang + 1)
                : null,
            icon: const Icon(Icons.chevron_right, size: 17),
            label: const Text('Berikutnya', style: TextStyle(fontSize: 11)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              minimumSize: const Size(0, 34),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
    );
  }
}
