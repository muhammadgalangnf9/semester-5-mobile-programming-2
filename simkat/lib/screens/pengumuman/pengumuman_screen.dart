import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/pengumuman_service.dart';
import '../../layouts/main_layout.dart';
import 'detail_pengumuman_screen.dart';
import 'form_pengumuman_screen.dart';

class PengumumanScreen extends StatefulWidget {
  final Map<String, dynamic> pengguna;

  const PengumumanScreen({super.key, required this.pengguna});

  @override
  State<PengumumanScreen> createState() => _PengumumanScreenState();
}

class _PengumumanScreenState extends State<PengumumanScreen> {
  List<dynamic> _daftarPengumuman = [];

  bool _isLoading = true;
  String? _errorMessage;

  int _currentPage = 1;
  int _lastPage = 1;
  int _totalPengumuman = 0;
  int _requestVersion = 0;

  String _roleAktual = '';

  late final TextEditingController _namaFilterController;

  DateTime? _tanggalDibuatFilter;
  String _statusFilter = 'semua';

  Timer? _filterDebounce;

  final Set<int> _sedangDiproses = {};

  bool get _bolehKelola => _roleAktual == 'warga_pj_kegiatan_dan_jadwal_ronda';

  bool get _bolehTinjau => _roleAktual == 'ketua_rt';

  bool get _adaFilter =>
      _namaFilterController.text.trim().isNotEmpty ||
      _tanggalDibuatFilter != null ||
      _statusFilter != 'semua';

  @override
  void initState() {
    super.initState();

    _namaFilterController = TextEditingController();

    _ambilDataPengumuman();
  }

  @override
  void dispose() {
    _filterDebounce?.cancel();
    _namaFilterController.dispose();

    super.dispose();
  }

  Future<void> _ambilDataPengumuman({int page = 1}) async {
    if (!mounted) return;

    final requestVersion = ++_requestVersion;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profil = await AuthService.getProfil();

      final role = profil['role']?.toString();

      if (role == null || role.isEmpty) {
        throw Exception('Role pengguna tidak ditemukan.');
      }

      if (!mounted || requestVersion != _requestVersion) return;

      setState(() {
        _roleAktual = role;
      });

      final namaPengumuman = _namaFilterController.text.trim();

      final tanggalDibuat = _tanggalDibuatFilter == null
          ? null
          : _formatTanggalQuery(_tanggalDibuatFilter!);

      final status = (_bolehKelola || _bolehTinjau) && _statusFilter != 'semua'
          ? _statusFilter
          : null;

      final response = _bolehKelola
          ? await PengumumanService.getPengumumanKelola(
              page: page,
              namaPengumuman: namaPengumuman,
              tanggalDibuat: tanggalDibuat,
              status: status,
            )
          : await PengumumanService.getPengumuman(
              role: role,
              page: page,
              namaPengumuman: namaPengumuman,
              tanggalDibuat: tanggalDibuat,
              status: status,
            );

      if (!mounted || requestVersion != _requestVersion) return;

      final data = response['data'] as List<dynamic>? ?? [];
      final meta = response['meta'] as Map<String, dynamic>? ?? {};

      setState(() {
        _daftarPengumuman = data;

        _currentPage = meta['current_page'] ?? 1;
        _lastPage = meta['last_page'] ?? 1;
        _totalPengumuman = meta['total'] ?? data.length;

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

  String _formatTanggalQuery(DateTime tanggal) {
    return '${tanggal.year.toString().padLeft(4, '0')}-'
        '${tanggal.month.toString().padLeft(2, '0')}-'
        '${tanggal.day.toString().padLeft(2, '0')}';
  }

  void _jadwalkanPencarianNama(String _) {
    _filterDebounce?.cancel();

    setState(() {});

    _filterDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        _ambilDataPengumuman(page: 1);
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

    await _ambilDataPengumuman(page: 1);
  }

  Future<void> _hapusFilterTanggal() async {
    _filterDebounce?.cancel();

    setState(() {
      _tanggalDibuatFilter = null;
    });

    await _ambilDataPengumuman(page: 1);
  }

  Future<void> _bersihkanFilter() async {
    _filterDebounce?.cancel();

    _namaFilterController.clear();

    setState(() {
      _tanggalDibuatFilter = null;
      _statusFilter = 'semua';
    });

    await _ambilDataPengumuman(page: 1);
  }

  Future<void> _bukaDetailPengumuman(int pengumumanId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DetailPengumumanScreen(
          pengumumanId: pengumumanId,
          role: _roleAktual,
        ),
      ),
    );

    if (mounted) {
      await _ambilDataPengumuman(page: _currentPage);
    }
  }

  Future<void> _bukaFormPengumuman({Map<String, dynamic>? pengumuman}) async {
    final tersimpan = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => FormPengumumanScreen(pengumuman: pengumuman),
      ),
    );

    if (tersimpan == true && mounted) {
      await _ambilDataPengumuman(page: _currentPage);
    }
  }

  Future<bool> _konfirmasiAksi({
    required String judul,
    required String pesan,
    required String teksTombol,
  }) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(judul, style: const TextStyle(fontSize: 17)),
        content: Text(pesan, style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(teksTombol),
          ),
        ],
      ),
    );

    return hasil == true;
  }

  Future<void> _jalankanAksi({
    required int id,
    required Future<void> Function() aksi,
    required String pesanBerhasil,
  }) async {
    if (_sedangDiproses.contains(id)) return;

    setState(() {
      _sedangDiproses.add(id);
    });

    try {
      await aksi();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(pesanBerhasil),
          backgroundColor: Colors.green.shade700,
        ),
      );

      await _ambilDataPengumuman(page: _currentPage);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _sedangDiproses.remove(id);
        });
      }
    }
  }

  Future<void> _hapusPengumuman(Map<String, dynamic> pengumuman) async {
    final id = int.tryParse(pengumuman['id']?.toString() ?? '');

    if (id == null) return;

    final konfirmasi = await _konfirmasiAksi(
      judul: 'Nonaktifkan pengumuman?',
      pesan: 'Pengumuman tidak akan tampil lagi sebagai pengumuman aktif.',
      teksTombol: 'Nonaktifkan',
    );

    if (!konfirmasi || !mounted) return;

    await _jalankanAksi(
      id: id,
      aksi: () => PengumumanService.hapusPengumuman(id),
      pesanBerhasil: 'Pengumuman berhasil dinonaktifkan.',
    );
  }

  Future<void> _aktifkanPengumuman(Map<String, dynamic> pengumuman) async {
    final id = int.tryParse(pengumuman['id']?.toString() ?? '');

    if (id == null) return;

    final konfirmasi = await _konfirmasiAksi(
      judul: 'Aktifkan sebagai draft?',
      pesan:
          'Pengumuman akan aktif kembali sebagai draft dan perlu '
          'diajukan untuk persetujuan Ketua RT sebelum diterbitkan.',
      teksTombol: 'Aktifkan',
    );

    if (!konfirmasi || !mounted) return;

    await _jalankanAksi(
      id: id,
      aksi: () => PengumumanService.ubahStatusPengumuman(id, 'draft'),
      pesanBerhasil: 'Pengumuman aktif kembali sebagai draft.',
    );
  }

  Future<void> _ajukanPengumuman(Map<String, dynamic> pengumuman) async {
    final id = int.tryParse(pengumuman['id']?.toString() ?? '');

    if (id == null) return;

    final konfirmasi = await _konfirmasiAksi(
      judul: 'Ajukan persetujuan?',
      pesan:
          'Pengumuman akan dikirim kepada Ketua RT untuk diperiksa '
          'sebelum diterbitkan.',
      teksTombol: 'Ajukan',
    );

    if (!konfirmasi || !mounted) return;

    await _jalankanAksi(
      id: id,
      aksi: () => PengumumanService.ajukanPersetujuanPengumuman(id),
      pesanBerhasil: 'Pengumuman diajukan untuk persetujuan Ketua RT.',
    );
  }

  String _formatTanggal(dynamic tanggal) {
    if (tanggal == null) return '-';

    try {
      final date = DateTime.parse(tanggal.toString()).toLocal();

      final hari = date.day.toString().padLeft(2, '0');
      final bulan = date.month.toString().padLeft(2, '0');
      final tahun = date.year.toString();

      return '$hari-$bulan-$tahun';
    } catch (_) {
      return '-';
    }
  }

  String _cuplikanIsi(String isi) {
    final teks = isi.replaceAll(RegExp(r'<[^>]*>'), '').trim();

    if (teks.length > 120) {
      return '${teks.substring(0, 120)}...';
    }

    return teks;
  }

  Future<void> _bagikanKeWhatsApp(Map<String, dynamic> pengumuman) async {
    final judul = pengumuman['judul']?.toString().trim() ?? '-';
    final isi = (pengumuman['isi']?.toString() ?? '')
        .replaceAll(
          RegExp(r'<br\s*/?>|</(p|div|li)\s*>', caseSensitive: false),
          '\n',
        )
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAll(RegExp(r'\n\s*\n+'), '\n\n')
        .trim();
    final tanggal = _formatTanggal(pengumuman['diterbitkan_pada']);
    final pesan = [
      'Pengumuman RT',
      '',
      judul,
      'Diterbitkan: $tanggal',
      if (isi.isNotEmpty) '',
      if (isi.isNotEmpty) isi,
    ].join('\n');

    await _bukaWhatsApp(pesan);
  }

  Future<void> _bukaWhatsApp(String pesan) async {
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
        backgroundColor: error ? Colors.red.shade700 : null,
      ),
    );
  }

  Widget _buildStatus(String status) {
    final label = switch (status) {
      'terbit' => 'Disetujui',
      'menunggu_persetujuan' => 'Menunggu Persetujuan',
      'ditolak' => 'Ditolak',
      'draft' => 'Draft',
      'nonaktif' => 'Nonaktif',
      _ => status,
    };

    final warna = switch (status) {
      'terbit' => Colors.green,
      'menunggu_persetujuan' => Colors.orange,
      'ditolak' => Colors.red,
      'draft' => Colors.grey,
      _ => Colors.grey.shade700,
    };

    final tampilkanLabelAktif = [
      'draft',
      'menunggu_persetujuan',
      'terbit',
    ].contains(status);

    Widget badge(String teks, Color warnaBadge) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: warnaBadge.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          teks,
          style: TextStyle(
            color: warnaBadge,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        badge(label, warna),
        if (tampilkanLabelAktif) badge('Aktif', Colors.green.shade700),
      ],
    );
  }

  Widget _buildFilter() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          TextField(
            controller: _namaFilterController,
            onChanged: _jadwalkanPencarianNama,
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Nama pengumuman',
              labelStyle: const TextStyle(fontSize: 11),
              hintText: 'Cari nama pengumuman...',
              hintStyle: TextStyle(fontSize: 11, color: Colors.grey.shade500),
              prefixIcon: const Icon(Icons.search, size: 19),
              suffixIcon: _namaFilterController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Hapus pencarian',
                      visualDensity: VisualDensity.compact,
                      onPressed: () {
                        _namaFilterController.clear();
                        _jadwalkanPencarianNama('');
                      },
                      icon: const Icon(Icons.close, size: 18),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pilihTanggalDibuat,
                  icon: const Icon(Icons.calendar_today_outlined, size: 15),
                  label: Text(
                    _tanggalDibuatFilter == null
                        ? 'Semua tanggal'
                        : _formatTanggal(
                            _formatTanggalQuery(_tanggalDibuatFilter!),
                          ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 10),
                  ),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 9,
                    ),
                    minimumSize: const Size(0, 36),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                ),
              ),
              if (_tanggalDibuatFilter != null)
                IconButton(
                  tooltip: 'Hapus filter tanggal',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  onPressed: _hapusFilterTanggal,
                  icon: const Icon(Icons.close, size: 18),
                ),
            ],
          ),
          if (_bolehKelola || _bolehTinjau) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _statusFilter,
              isExpanded: true,
              decoration: InputDecoration(
                isDense: true,
                labelText: 'Filter label',
                labelStyle: const TextStyle(fontSize: 11),
                suffix: Text(
                  'Total: $_totalPengumuman',
                  style: TextStyle(
                    fontSize: 10,
                    color: Colors.blue.shade800,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
              ),
              style: const TextStyle(fontSize: 11, color: Colors.black87),
              items: [
                const DropdownMenuItem(
                  value: 'semua',
                  child: Text('Semua Label'),
                ),
                if (_bolehKelola)
                  const DropdownMenuItem(value: 'draft', child: Text('Draft')),
                const DropdownMenuItem(
                  value: 'menunggu_persetujuan',
                  child: Text('Menunggu Persetujuan'),
                ),
                const DropdownMenuItem(
                  value: 'terbit',
                  child: Text('Disetujui'),
                ),
                const DropdownMenuItem(
                  value: 'ditolak',
                  child: Text('Ditolak'),
                ),
                if (_bolehKelola)
                  const DropdownMenuItem(
                    value: 'nonaktif',
                    child: Text('Nonaktif'),
                  ),
              ],
              onChanged: (status) {
                if (status == null) return;

                _filterDebounce?.cancel();

                setState(() {
                  _statusFilter = status;
                });

                _ambilDataPengumuman(page: 1);
              },
            ),
          ],
          if (_adaFilter) ...[
            const SizedBox(height: 5),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _bersihkanFilter,
                icon: const Icon(Icons.filter_alt_off_outlined, size: 15),
                label: const Text(
                  'Bersihkan filter',
                  style: TextStyle(fontSize: 10),
                ),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  minimumSize: const Size(0, 30),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPagination() {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Halaman $_currentPage dari $_lastPage',
            style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
          Row(
            children: [
              _buildPageButton(
                icon: Icons.chevron_left,
                enabled: _currentPage > 1,
                onPressed: () {
                  _ambilDataPengumuman(page: _currentPage - 1);
                },
              ),
              const SizedBox(width: 4),
              _buildPageButton(
                icon: Icons.chevron_right,
                enabled: _currentPage < _lastPage,
                onPressed: () {
                  _ambilDataPengumuman(page: _currentPage + 1);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPageButton({
    required IconData icon,
    required bool enabled,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: enabled ? onPressed : null,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          border: Border.all(
            color: enabled ? Colors.grey.shade300 : Colors.grey.shade200,
          ),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Icon(
          icon,
          size: 21,
          color: enabled ? Colors.blue.shade700 : Colors.grey.shade300,
        ),
      ),
    );
  }

  Widget _buildHeader(bool isDesktop) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 8,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Daftar Pengumuman',
              style: TextStyle(
                fontSize: isDesktop ? 19 : 17,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Informasi dan pemberitahuan lingkungan RT.',
              style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
            ),
          ],
        ),
        if (_bolehKelola)
          ElevatedButton.icon(
            onPressed: () => _bukaFormPengumuman(),
            icon: const Icon(Icons.add, size: 17),
            label: const Text(
              'Tambah Pengumuman',
              style: TextStyle(fontSize: 11),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue.shade700,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              minimumSize: const Size(0, 36),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDaftarPengumuman() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 38),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () {
                _ambilDataPengumuman(page: _currentPage);
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Coba Lagi', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      );
    }

    if (_daftarPengumuman.isEmpty) {
      return RefreshIndicator(
        onRefresh: () {
          return _ambilDataPengumuman(page: _currentPage);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 65),
            const Icon(Icons.campaign_outlined, size: 42, color: Colors.grey),
            const SizedBox(height: 10),
            Center(
              child: Text(
                _adaFilter
                    ? 'Tidak ada pengumuman yang sesuai filter.'
                    : 'Belum ada pengumuman.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () {
        return _ambilDataPengumuman(page: _currentPage);
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 4),
        itemCount: _daftarPengumuman.length,
        separatorBuilder: (_, _) {
          return const SizedBox(height: 7);
        },
        itemBuilder: (context, index) {
          final pengumuman = Map<String, dynamic>.from(
            _daftarPengumuman[index],
          );

          return _buildKartuPengumuman(pengumuman);
        },
      ),
    );
  }

  Widget _buildKartuPengumuman(Map<String, dynamic> pengumuman) {
    final id = int.tryParse(pengumuman['id']?.toString() ?? '');

    final judul = pengumuman['judul']?.toString() ?? '-';
    final isi = pengumuman['isi']?.toString() ?? '';
    final status = pengumuman['status']?.toString() ?? 'terbit';

    final tanggal = _formatTanggal(
      status == 'terbit'
          ? pengumuman['diterbitkan_pada']
          : pengumuman['updated_at'] ?? pengumuman['created_at'],
    );

    final labelTanggal = status == 'terbit'
        ? 'Diterbitkan'
        : status == 'menunggu_persetujuan'
        ? 'Diajukan'
        : 'Diperbarui';

    final sedangDiproses = id != null && _sedangDiproses.contains(id);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 17,
                  backgroundColor: Colors.blue.shade50,
                  child: Icon(
                    Icons.campaign_outlined,
                    color: Colors.blue.shade800,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        judul,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _cuplikanIsi(isi),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade600,
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 11,
                            color: Colors.grey.shade500,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '$labelTanggal: $tanggal',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (_bolehKelola || _bolehTinjau) ...[
                        const SizedBox(height: 6),
                        _buildStatus(status),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const Divider(height: 14),
            _buildAksiPengumuman(
              pengumuman: pengumuman,
              id: id,
              status: status,
              sedangDiproses: sedangDiproses,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAksiPengumuman({
    required Map<String, dynamic> pengumuman,
    required int? id,
    required String status,
    required bool sedangDiproses,
  }) {
    return Row(
      children: [
        const Spacer(),
        if (status == 'terbit')
          TextButton.icon(
            onPressed: sedangDiproses
                ? null
                : () => _bagikanKeWhatsApp(pengumuman),
            icon: const Icon(Icons.chat_outlined, size: 17),
            label: const Text('WhatsApp', style: TextStyle(fontSize: 11)),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF25D366),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              minimumSize: const Size(0, 32),
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        if (sedangDiproses)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: SizedBox(
              width: 15,
              height: 15,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        _buildActionButton(
          tooltip: 'Lihat detail',
          icon: Icons.visibility_outlined,
          color: Colors.blue.shade700,
          onPressed: id == null || sedangDiproses
              ? null
              : () => _bukaDetailPengumuman(id),
        ),
        if (_bolehKelola) ...[
          _buildActionButton(
            tooltip: 'Edit pengumuman',
            icon: Icons.edit_outlined,
            color: Colors.green.shade700,
            onPressed: id == null || sedangDiproses
                ? null
                : () => _bukaFormPengumuman(pengumuman: pengumuman),
          ),
          if (status == 'draft' || status == 'ditolak')
            _buildActionButton(
              tooltip: 'Ajukan persetujuan',
              icon: Icons.send_outlined,
              color: Colors.green.shade700,
              onPressed: id == null || sedangDiproses
                  ? null
                  : () => _ajukanPengumuman(pengumuman),
            ),
          _buildActionButton(
            tooltip: status == 'nonaktif'
                ? 'Aktifkan pengumuman'
                : 'Nonaktifkan pengumuman',
            icon: status == 'nonaktif'
                ? Icons.restart_alt
                : Icons.block_outlined,
            color: status == 'nonaktif'
                ? Colors.green.shade700
                : Colors.red.shade700,
            onPressed: id == null || sedangDiproses
                ? null
                : () {
                    if (status == 'nonaktif') {
                      _aktifkanPengumuman(pengumuman);
                    } else {
                      _hapusPengumuman(pengumuman);
                    }
                  },
          ),
        ],
      ],
    );
  }

  Widget _buildActionButton({
    required String tooltip,
    required IconData icon,
    required Color color,
    required VoidCallback? onPressed,
  }) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: color),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MainLayout(
      title: 'Pengumuman',
      selectedMenu: 'Pengumuman',
      pengguna: widget.pengguna,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isDesktop = constraints.maxWidth >= 1000;

          return Padding(
            padding: EdgeInsets.all(isDesktop ? 22 : 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(isDesktop),
                const SizedBox(height: 11),
                _buildFilter(),
                const SizedBox(height: 10),
                Expanded(child: _buildDaftarPengumuman()),
                if (!_isLoading && _errorMessage == null) _buildPagination(),
              ],
            ),
          );
        },
      ),
    );
  }
}
