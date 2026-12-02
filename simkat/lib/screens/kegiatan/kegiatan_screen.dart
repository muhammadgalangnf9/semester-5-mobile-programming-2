import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/kegiatan_service.dart';
import '../../layouts/main_layout.dart';
import 'form_kegiatan_screen.dart';

class KegiatanScreen extends StatefulWidget {
  final Map<String, dynamic> pengguna;

  const KegiatanScreen({super.key, required this.pengguna});

  @override
  State<KegiatanScreen> createState() => _KegiatanScreenState();
}

class _KegiatanScreenState extends State<KegiatanScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  List<Map<String, dynamic>> _daftarKegiatan = [];

  int _currentPage = 1;
  int _lastPage = 1;
  int _totalKegiatan = 0;
  int _requestVersion = 0;

  String _roleAktual = '';

  late final TextEditingController _namaFilterController;

  DateTime? _tanggalDibuatFilter;
  String _statusFilter = 'semua';

  Timer? _filterDebounce;

  bool get _bolehKelola => _roleAktual == 'warga_pj_kegiatan_dan_jadwal_ronda';

  bool get _adaFilter =>
      _namaFilterController.text.trim().isNotEmpty ||
      _tanggalDibuatFilter != null ||
      _statusFilter != 'semua';

  @override
  void initState() {
    super.initState();
    _namaFilterController = TextEditingController();
    _ambilDataKegiatan();
  }

  @override
  void dispose() {
    _filterDebounce?.cancel();
    _namaFilterController.dispose();
    super.dispose();
  }

  // =========================================================
  // AMBIL DATA
  // =========================================================

  Future<void> _ambilDataKegiatan({int? page}) async {
    final halaman = page ?? _currentPage;
    final requestVersion = ++_requestVersion;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _roleAktual = '';
    });

    try {
      final profil = await AuthService.getProfil();
      final role = profil['role']?.toString();

      if (role == null || role.isEmpty) {
        throw Exception('Role pengguna tidak ditemukan.');
      }

      if (!mounted || requestVersion != _requestVersion) return;

      setState(() => _roleAktual = role);

      final namaKegiatan = _namaFilterController.text.trim();

      final tanggalDibuat = _tanggalDibuatFilter == null
          ? null
          : _formatTanggalQuery(_tanggalDibuatFilter!);

      final status = _statusFilter == 'semua' ? null : _statusFilter;

      final response = switch (role) {
        'ketua_rt' => await KegiatanService.getKegiatanKetuaRT(
          page: halaman,
          namaKegiatan: namaKegiatan,
          tanggalDibuat: tanggalDibuat,
        ),
        'warga_pj_kegiatan_dan_jadwal_ronda' =>
          await KegiatanService.getKegiatanWargaPJ(
            page: halaman,
            namaKegiatan: namaKegiatan,
            tanggalDibuat: tanggalDibuat,
            status: status,
          ),
        'warga_biasa' || 'warga_pj_iuran_dan_denda_ronda' =>
          await KegiatanService.getKegiatanWarga(
            page: halaman,
            namaKegiatan: namaKegiatan,
            tanggalDibuat: tanggalDibuat,
            role: role,
          ),
        _ => throw Exception('Role pengguna tidak memiliki akses kegiatan.'),
      };

      final data = response['data'];
      final meta = response['meta'];

      if (data is! List) {
        throw Exception('Format data kegiatan tidak valid.');
      }

      final hasil = data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      final metadata = meta is Map
          ? Map<String, dynamic>.from(meta)
          : <String, dynamic>{};

      if (!mounted || requestVersion != _requestVersion) return;

      setState(() {
        _daftarKegiatan = hasil;

        _currentPage =
            int.tryParse(metadata['current_page']?.toString() ?? '') ?? halaman;

        _lastPage = int.tryParse(metadata['last_page']?.toString() ?? '') ?? 1;

        _totalKegiatan =
            int.tryParse(metadata['total']?.toString() ?? '') ?? hasil.length;

        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || requestVersion != _requestVersion) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _refreshData() async {
    await _ambilDataKegiatan(page: _currentPage);
  }

  // =========================================================
  // FORMAT TANGGAL
  // =========================================================

  String _formatTanggalQuery(DateTime tanggal) {
    return '${tanggal.year.toString().padLeft(4, '0')}-'
        '${tanggal.month.toString().padLeft(2, '0')}-'
        '${tanggal.day.toString().padLeft(2, '0')}';
  }

  String _formatTanggal(String? tanggal) {
    if (tanggal == null || tanggal.isEmpty) return '-';

    final parsed = DateTime.tryParse(tanggal);

    if (parsed == null) return tanggal;

    const namaBulan = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];

    return '${parsed.day} ${namaBulan[parsed.month - 1]} ${parsed.year}';
  }

  String _formatTanggalWaktu(dynamic tanggal) {
    if (tanggal == null || tanggal.toString().isEmpty) return '-';

    final parsed = DateTime.tryParse(tanggal.toString());
    if (parsed == null) return tanggal.toString();

    final waktu =
        '${parsed.hour.toString().padLeft(2, '0')}:'
        '${parsed.minute.toString().padLeft(2, '0')}';
    return '${_formatTanggal(parsed.toIso8601String())}, pukul $waktu';
  }

  Future<void> _bagikanKeWhatsApp(Map<String, dynamic> kegiatan) async {
    final nama = kegiatan['nama_kegiatan']?.toString().trim() ?? '-';
    final jenis = kegiatan['jenis_kegiatan']?.toString().trim() ?? '-';
    final lokasi = kegiatan['lokasi']?.toString().trim() ?? '-';
    final mulai = _formatTanggalWaktu(kegiatan['tanggal_mulai']);
    final tanggalSelesai = kegiatan['tanggal_selesai'];
    final jadwal = tanggalSelesai == null
        ? mulai
        : '$mulai - ${_formatTanggalWaktu(tanggalSelesai)}';
    final deskripsi = kegiatan['deskripsi']?.toString().trim() ?? '';
    final poster = kegiatan['link_poster']?.toString().trim() ?? '';

    final pesan = [
      'Info Kegiatan RT',
      '',
      nama,
      'Jenis: $jenis',
      'Waktu: $jadwal',
      'Lokasi: $lokasi',
      if (deskripsi.isNotEmpty) 'Deskripsi: $deskripsi',
      if (poster.isNotEmpty) 'Poster: $poster',
    ].join('\n');

    final uri = Uri.https('wa.me', '/', {'text': pesan});

    try {
      final berhasilDibuka = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );

      if (!berhasilDibuka && mounted) {
        _tampilkanPesan('Tidak dapat membuka WhatsApp.', error: true);
      }
    } on MissingPluginException {
      if (!mounted) return;

      _tampilkanPesan(
        'Plugin WhatsApp belum aktif. Hentikan lalu jalankan ulang aplikasi.',
        error: true,
      );
    } catch (e) {
      if (!mounted) return;

      _tampilkanPesan('Gagal membuka WhatsApp: ${e.toString()}', error: true);
    }
  }

  // =========================================================
  // FILTER
  // =========================================================

  void _jadwalkanPencarianNama(String _) {
    _filterDebounce?.cancel();

    setState(() {});

    _filterDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        _ambilDataKegiatan(page: 1);
      }
    });
  }

  Future<void> _pilihTanggalDibuat() async {
    final tanggal = await showDatePicker(
      context: context,
      initialDate: _tanggalDibuatFilter ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (tanggal == null || !mounted) return;

    _filterDebounce?.cancel();

    setState(() {
      _tanggalDibuatFilter = DateTime(tanggal.year, tanggal.month, tanggal.day);
    });

    await _ambilDataKegiatan(page: 1);
  }

  Future<void> _hapusFilterTanggal() async {
    _filterDebounce?.cancel();

    setState(() {
      _tanggalDibuatFilter = null;
    });

    await _ambilDataKegiatan(page: 1);
  }

  Future<void> _bersihkanFilter() async {
    _filterDebounce?.cancel();
    _namaFilterController.clear();

    setState(() {
      _tanggalDibuatFilter = null;
      _statusFilter = 'semua';
    });

    await _ambilDataKegiatan(page: 1);
  }

  Widget _buildFilter() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _namaFilterController,
              onChanged: _jadwalkanPencarianNama,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Nama kegiatan',
                labelStyle: const TextStyle(fontSize: 12),
                hintText: 'Cari nama kegiatan',
                hintStyle: const TextStyle(fontSize: 12),
                prefixIcon: const Icon(Icons.search, size: 19),
                suffixIcon: _namaFilterController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _namaFilterController.clear();
                          _jadwalkanPencarianNama('');
                        },
                        icon: const Icon(Icons.close, size: 18),
                      ),
                border: const OutlineInputBorder(),
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
              ),
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pilihTanggalDibuat,
                    icon: const Icon(Icons.calendar_today_outlined, size: 16),
                    label: Text(
                      _tanggalDibuatFilter == null
                          ? 'Semua tanggal'
                          : _formatTanggal(
                              _formatTanggalQuery(_tanggalDibuatFilter!),
                            ),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 9,
                      ),
                      minimumSize: const Size(0, 36),
                    ),
                  ),
                ),
                if (_tanggalDibuatFilter != null)
                  IconButton(
                    tooltip: 'Hapus filter tanggal',
                    onPressed: _hapusFilterTanggal,
                    icon: const Icon(Icons.close, size: 18),
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
            if (_bolehKelola) ...[
              const SizedBox(height: 9),
              DropdownButtonFormField<String>(
                initialValue: _statusFilter,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Filter status',
                  labelStyle: TextStyle(fontSize: 12),
                  prefixIcon: Icon(Icons.filter_list, size: 19),
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'semua',
                    child: Text('Semua Status', style: TextStyle(fontSize: 12)),
                  ),
                  DropdownMenuItem(
                    value: 'disetujui',
                    child: Text('Disetujui', style: TextStyle(fontSize: 12)),
                  ),
                  DropdownMenuItem(
                    value: 'menunggu_persetujuan',
                    child: Text(
                      'Menunggu Persetujuan',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'draft',
                    child: Text('Draft', style: TextStyle(fontSize: 12)),
                  ),
                  DropdownMenuItem(
                    value: 'ditolak',
                    child: Text('Ditolak', style: TextStyle(fontSize: 12)),
                  ),
                  DropdownMenuItem(
                    value: 'nonaktif',
                    child: Text('Nonaktif', style: TextStyle(fontSize: 12)),
                  ),
                ],
                onChanged: (status) {
                  if (status == null) return;

                  _filterDebounce?.cancel();

                  setState(() => _statusFilter = status);

                  _ambilDataKegiatan(page: 1);
                },
              ),
            ],
            if (_adaFilter)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _bersihkanFilter,
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
                  label: const Text(
                    'Bersihkan filter',
                    style: TextStyle(fontSize: 11),
                  ),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // NAVIGASI
  // =========================================================

  Future<void> _bukaDetail(Map<String, dynamic> kegiatan) async {
    final id = int.tryParse(kegiatan['id']?.toString() ?? '');

    if (id == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('ID kegiatan tidak valid.')));
      return;
    }

    await Navigator.pushNamed(
      context,
      '/detail-kegiatan',
      arguments: {
        'kegiatanId': id,
        'pengguna': {...widget.pengguna, 'role': _roleAktual},
      },
    );

    if (mounted) {
      await _ambilDataKegiatan(page: _currentPage);
    }
  }

  Future<void> _bukaFormKegiatan({Map<String, dynamic>? kegiatan}) async {
    final tersimpan = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => FormKegiatanScreen(kegiatan: kegiatan)),
    );

    if (tersimpan == true && mounted) {
      await _ambilDataKegiatan(page: _currentPage);
    }
  }

  // =========================================================
  // NONAKTIFKAN KEGIATAN
  // =========================================================

  Future<void> _nonaktifkanKegiatan(Map<String, dynamic> kegiatan) async {
    final id = int.tryParse(kegiatan['id']?.toString() ?? '');

    if (id == null) return;

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Nonaktifkan kegiatan?'),
        content: const Text('Kegiatan akan disembunyikan dari warga.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );

    if (konfirmasi != true) return;

    try {
      await KegiatanService.nonaktifkanKegiatan(id);

      if (!mounted) return;

      _tampilkanPesan('Kegiatan berhasil dinonaktifkan.');

      await _ambilDataKegiatan(page: _currentPage);
    } catch (e) {
      if (!mounted) return;

      _tampilkanPesan(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  // =========================================================
  // AKTIFKAN KEGIATAN
  // =========================================================

  Future<void> _aktifkanKegiatan(Map<String, dynamic> kegiatan) async {
    final id = int.tryParse(kegiatan['id']?.toString() ?? '');

    if (id == null) return;

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Aktifkan kembali kegiatan?'),
        content: const Text(
          'Kegiatan akan kembali menjadi draft dan perlu diajukan ulang '
          'untuk persetujuan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Aktifkan'),
          ),
        ],
      ),
    );

    if (konfirmasi != true) return;

    try {
      await KegiatanService.aktifkanKegiatan(id);

      if (!mounted) return;

      _tampilkanPesan(
        'Kegiatan diaktifkan kembali sebagai draft. '
        'Ajukan ulang untuk persetujuan.',
      );

      await _ambilDataKegiatan(page: _currentPage);
    } catch (e) {
      if (!mounted) return;

      _tampilkanPesan(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  // =========================================================
  // AJUKAN KEGIATAN
  // =========================================================

  Future<void> _ajukanKegiatan(Map<String, dynamic> kegiatan) async {
    final id = int.tryParse(kegiatan['id']?.toString() ?? '');

    if (id == null) return;

    try {
      await KegiatanService.ajukanKegiatan(id);

      if (!mounted) return;

      _tampilkanPesan('Kegiatan berhasil diajukan untuk persetujuan.');

      await _ambilDataKegiatan(page: _currentPage);
    } catch (e) {
      if (!mounted) return;

      _tampilkanPesan(
        e.toString().replaceFirst('Exception: ', ''),
        error: true,
      );
    }
  }

  // =========================================================
  // PESAN
  // =========================================================

  void _tampilkanPesan(String pesan, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(pesan),
        backgroundColor: error ? Colors.red : null,
      ),
    );
  }

  // =========================================================
  // STATUS
  // =========================================================

  String _labelStatus(String? status) {
    switch (status) {
      case 'draft':
        return 'Draft';
      case 'menunggu_persetujuan':
        return 'Menunggu Persetujuan';
      case 'disetujui':
        return 'Disetujui';
      case 'ditolak':
        return 'Ditolak';
      case 'selesai':
        return 'Selesai';
      case 'nonaktif':
        return 'Nonaktif';
      default:
        return status ?? 'Tidak diketahui';
    }
  }

  Color _warnaStatus(String? status) {
    switch (status) {
      case 'draft':
        return Colors.grey;
      case 'menunggu_persetujuan':
        return Colors.orange;
      case 'disetujui':
        return Colors.green;
      case 'ditolak':
        return Colors.red;
      case 'selesai':
        return Colors.blue;
      case 'nonaktif':
        return Colors.grey.shade700;
      default:
        return Colors.grey;
    }
  }

  Widget _buildStatus(String? status) {
    final warna = _warnaStatus(status);

    final bolehLihatBadgePersetujuan = const {
      'ketua_rt',
      'warga_pj_kegiatan_dan_jadwal_ronda',
    }.contains(_roleAktual);

    final tampilkanStatus = status != 'disetujui' || bolehLihatBadgePersetujuan;

    final tampilkanLabelAktif =
        bolehLihatBadgePersetujuan &&
        const {'draft', 'menunggu_persetujuan', 'disetujui'}.contains(status);

    if (!tampilkanStatus && !tampilkanLabelAktif) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: 6,
      runSpacing: 5,
      children: [
        if (tampilkanStatus)
          _buildBadge(label: _labelStatus(status), warna: warna),
        if (tampilkanLabelAktif)
          _buildBadge(label: 'Aktif', warna: Colors.green),
      ],
    );
  }

  Widget _buildBadge({required String label, required Color warna}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: warna.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: warna,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // =========================================================
  // HEADER
  // =========================================================

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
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
              Icons.event_note_outlined,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Data Kegiatan',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Total $_totalKegiatan kegiatan terdaftar',
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ],
            ),
          ),
          if (_bolehKelola)
            IconButton(
              tooltip: 'Tambah Kegiatan',
              onPressed: () => _bukaFormKegiatan(),
              icon: const Icon(
                Icons.add_circle_outline,
                color: Colors.white,
                size: 23,
              ),
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              padding: EdgeInsets.zero,
            ),
        ],
      ),
    );
  }

  // =========================================================
  // INFORMASI KEGIATAN
  // =========================================================

  Widget _buildInfo(IconData icon, String teks) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade600),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            teks,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // KARTU KEGIATAN
  // =========================================================

  Widget _buildKartuKegiatan(Map<String, dynamic> kegiatan) {
    final nama = kegiatan['nama_kegiatan']?.toString() ?? '-';
    final jenis = kegiatan['jenis_kegiatan']?.toString() ?? '-';
    final lokasi = kegiatan['lokasi']?.toString() ?? '-';

    final tanggal = _formatTanggal(kegiatan['tanggal_mulai']?.toString());

    final status = kegiatan['status']?.toString();

    final warnaUtama = Theme.of(context).colorScheme.primary;

    return Card(
      elevation: 0.5,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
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
                    color: warnaUtama.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    Icons.event_outlined,
                    color: warnaUtama,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: MainLayout.textColor,
                        ),
                      ),
                      const SizedBox(height: 7),
                      _buildStatus(status),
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
                _buildInfo(Icons.category_outlined, jenis),
                _buildInfo(Icons.calendar_today_outlined, tanggal),
                _buildInfo(Icons.location_on_outlined, lokasi),
              ],
            ),
            const SizedBox(height: 9),
            Divider(height: 1, color: Colors.grey.shade200),
            const SizedBox(height: 5),
            _buildAksiKegiatan(kegiatan, status),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // AKSI KEGIATAN
  // =========================================================

  Widget _buildAksiKegiatan(Map<String, dynamic> kegiatan, String? status) {
    final aksi = <Widget>[];

    aksi.add(
      _buildTombolAksi(
        icon: Icons.visibility_outlined,
        label: 'Detail',
        warna: Theme.of(context).colorScheme.primary,
        onPressed: () => _bukaDetail(kegiatan),
      ),
    );

    if (status == 'disetujui' || status == 'selesai') {
      aksi.add(
        _buildTombolAksi(
          icon: Icons.chat_outlined,
          label: 'WhatsApp',
          warna: const Color(0xFF25D366),
          onPressed: () => _bagikanKeWhatsApp(kegiatan),
        ),
      );
    }

    if (_bolehKelola) {
      if (status != 'selesai' && status != 'nonaktif') {
        aksi.add(
          _buildTombolAksi(
            icon: Icons.edit_outlined,
            label: 'Edit',
            warna: Theme.of(context).colorScheme.primary,
            onPressed: () => _bukaFormKegiatan(kegiatan: kegiatan),
          ),
        );
      }

      if (status == 'draft' || status == 'ditolak') {
        aksi.add(
          _buildTombolAksi(
            icon: Icons.send_outlined,
            label: 'Ajukan',
            warna: Colors.green.shade700,
            onPressed: () => _ajukanKegiatan(kegiatan),
          ),
        );
      }

      if (status == 'nonaktif') {
        aksi.add(
          _buildTombolAksi(
            icon: Icons.check_circle_outline,
            label: 'Aktifkan',
            warna: Colors.green.shade700,
            onPressed: () => _aktifkanKegiatan(kegiatan),
          ),
        );
      } else {
        aksi.add(
          _buildTombolAksi(
            icon: Icons.block_outlined,
            label: 'Nonaktifkan',
            warna: Colors.red.shade700,
            onPressed: () => _nonaktifkanKegiatan(kegiatan),
          ),
        );
      }
    }

    return Wrap(spacing: 5, runSpacing: 3, children: aksi);
  }

  Widget _buildTombolAksi({
    required IconData icon,
    required String label,
    required Color warna,
    required VoidCallback onPressed,
  }) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 15),
      label: Text(label, style: const TextStyle(fontSize: 11)),
      style: TextButton.styleFrom(
        foregroundColor: warna,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        minimumSize: const Size(0, 30),
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  // =========================================================
  // PAGINATION
  // =========================================================

  Widget _buildPagination() {
    if (_lastPage <= 1) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          OutlinedButton(
            onPressed: _currentPage > 1 && !_isLoading
                ? () => _ambilDataKegiatan(page: _currentPage - 1)
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(38, 34),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
            child: const Icon(Icons.chevron_left, size: 19),
          ),
          const SizedBox(width: 12),
          Text(
            'Halaman $_currentPage dari $_lastPage',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: MainLayout.textColor,
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: _currentPage < _lastPage && !_isLoading
                ? () => _ambilDataKegiatan(page: _currentPage + 1)
                : null,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(38, 34),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
            child: const Icon(Icons.chevron_right, size: 19),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // KONTEN UTAMA
  // =========================================================

  Widget _buildKonten() {
    if (_isLoading && _daftarKegiatan.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _daftarKegiatan.isEmpty) {
      return _buildError();
    }

    return RefreshIndicator(
      onRefresh: _refreshData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          _buildHeader(),
          const SizedBox(height: 11),
          _buildFilter(),
          const SizedBox(height: 13),
          if (_daftarKegiatan.isEmpty)
            _buildKosong()
          else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Daftar Kegiatan',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: MainLayout.textColor,
                  ),
                ),
                Text(
                  '$_totalKegiatan kegiatan',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
            const SizedBox(height: 9),
            ..._daftarKegiatan.map(
              (kegiatan) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildKartuKegiatan(kegiatan),
              ),
            ),
            _buildPagination(),
          ],
        ],
      ),
    );
  }

  // =========================================================
  // KOSONG
  // =========================================================

  Widget _buildKosong() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.event_busy_outlined,
            size: 48,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 10),
          Text(
            _adaFilter
                ? 'Tidak ada kegiatan yang sesuai filter.'
                : 'Belum ada kegiatan.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
          ),
          if (_adaFilter) ...[
            const SizedBox(height: 7),
            TextButton.icon(
              onPressed: _bersihkanFilter,
              icon: const Icon(Icons.filter_alt_off_outlined, size: 16),
              label: const Text(
                'Bersihkan filter',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ],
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
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 42, color: Colors.red),
              const SizedBox(height: 10),
              Text(
                _errorMessage ?? 'Terjadi kesalahan.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: () => _ambilDataKegiatan(),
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
  // HALAMAN UTAMA
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return MainLayout(
      title: 'Kegiatan',
      selectedMenu: 'Kegiatan',
      pengguna: widget.pengguna,
      child: Column(
        children: [
          if (_isLoading && _daftarKegiatan.isNotEmpty)
            const LinearProgressIndicator(minHeight: 2),

          if (_errorMessage != null && _daftarKegiatan.isNotEmpty)
            Material(
              color: Colors.red.shade50,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline,
                      color: Colors.red,
                      size: 17,
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(fontSize: 11, color: Colors.red),
                      ),
                    ),
                    IconButton(
                      onPressed: () => _ambilDataKegiatan(),
                      icon: const Icon(Icons.refresh, size: 17),
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
            ),

          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final lebar = constraints.maxWidth;

                final padding = lebar < 600
                    ? 12.0
                    : lebar < 1000
                    ? 18.0
                    : 24.0;

                final maxWidth = lebar >= 1200 ? 1050.0 : double.infinity;

                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: EdgeInsets.all(padding),
                      child: _buildKonten(),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
