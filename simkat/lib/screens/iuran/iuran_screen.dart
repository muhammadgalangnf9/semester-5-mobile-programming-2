import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/iuran_service.dart';
import '../../layouts/main_layout.dart';

class IuranScreen extends StatefulWidget {
  final Map<String, dynamic> pengguna;

  const IuranScreen({super.key, required this.pengguna});

  @override
  State<IuranScreen> createState() => _IuranScreenState();
}

class _IuranScreenState extends State<IuranScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  String _role = '';
  late Map<String, dynamic> _penggunaAktual;
  int _currentPage = 1;
  int _lastPage = 1;
  int _requestVersion = 0;
  int? _filterBulan;
  int? _filterTahun;
  late final TextEditingController _searchController;
  Timer? _searchDebounce;
  List<Map<String, dynamic>> _iurans = [];
  List<Map<String, dynamic>> _kegiatanDisetujui = [];

  static const List<String> _namaBulan = [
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

  bool get _bolehKelola => _role == 'warga_pj_iuran_dan_denda_ronda';
  bool get _adaFilter =>
      _searchController.text.trim().isNotEmpty ||
      _filterBulan != null ||
      _filterTahun != null;

  @override
  void initState() {
    super.initState();
    _role = widget.pengguna['role']?.toString() ?? '';
    _penggunaAktual = Map<String, dynamic>.from(widget.pengguna);
    _searchController = TextEditingController();
    _ambilData();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _ambilData({int page = 1}) async {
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
      final response = await IuranService.getIuran(
        role: role,
        page: page,
        search: _searchController.text,
        bulan: _filterBulan,
        tahun: _filterTahun,
      );
      final data = response['data'];
      final meta = response['meta'];
      if (data is! List) {
        throw Exception('Format daftar iuran tidak valid.');
      }

      final iurans = data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final kegiatan = response['kegiatan_disetujui'];
      final kegiatanDisetujui = kegiatan is List
          ? kegiatan
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList()
          : <Map<String, dynamic>>[];
      final metadata = meta is Map
          ? Map<String, dynamic>.from(meta)
          : <String, dynamic>{};

      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _role = role;
        _penggunaAktual = Map<String, dynamic>.from(profil);
        _iurans = iurans;
        _kegiatanDisetujui = kegiatanDisetujui;
        _currentPage =
            int.tryParse(metadata['current_page']?.toString() ?? '') ?? page;
        _lastPage = int.tryParse(metadata['last_page']?.toString() ?? '') ?? 1;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _jadwalkanPencarian(String _) {
    _searchDebounce?.cancel();
    setState(() {});
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _ambilData(page: 1);
    });
  }

  Future<void> _ubahFilter({
    int? bulan,
    int? tahun,
    bool hapusBulan = false,
    bool hapusTahun = false,
  }) async {
    _searchDebounce?.cancel();
    setState(() {
      if (hapusBulan || bulan != null) _filterBulan = bulan;
      if (hapusTahun || tahun != null) _filterTahun = tahun;
    });
    await _ambilData(page: 1);
  }

  Future<void> _bersihkanFilter() async {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {
      _filterBulan = null;
      _filterTahun = null;
    });
    await _ambilData(page: 1);
  }

  Widget _buildFilter() {
    final tahunSekarang = DateTime.now().year;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              onChanged: _jadwalkanPencarian,
              decoration: InputDecoration(
                labelText: 'Cari iuran',
                hintText: 'Nama iuran atau kegiatan',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _searchController.clear();
                          _jadwalkanPencarian('');
                        },
                        icon: const Icon(Icons.close),
                      ),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _filterBulan,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Bulan dibuat',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Semua bulan'),
                      ),
                      ...List.generate(
                        _namaBulan.length,
                        (index) => DropdownMenuItem<int?>(
                          value: index + 1,
                          child: Text(_namaBulan[index]),
                        ),
                      ),
                    ],
                    onChanged: (bulan) => _ubahFilter(bulan: bulan, hapusBulan: bulan == null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _filterTahun,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tahun dibuat',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(
                        value: null,
                        child: Text('Semua tahun'),
                      ),
                      ...List.generate(
                        tahunSekarang - 1999,
                        (index) => DropdownMenuItem<int?>(
                          value: tahunSekarang - index,
                          child: Text((tahunSekarang - index).toString()),
                        ),
                      ),
                    ],
                    onChanged: (tahun) => _ubahFilter(tahun: tahun, hapusTahun: tahun == null),
                  ),
                ),
              ],
            ),
            if (_adaFilter)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _bersihkanFilter,
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  label: const Text('Bersihkan filter'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _bukaForm({int? kegiatanId}) async {
    final tersimpan = await Navigator.pushNamed(
      context,
      '/form-iuran',
      arguments: {'kegiatanId': kegiatanId},
    );
    if (tersimpan == true && mounted) {
      await _ambilData(page: _currentPage);
    }
  }

  Future<void> _bukaDetail(Map<String, dynamic> iuran) async {
    final tersimpan = await Navigator.pushNamed(
      context,
      '/detail-iuran',
      arguments: {'iuranId': iuran['id'], 'role': _role},
    );
    if (tersimpan == true && mounted) {
      await _ambilData(page: _currentPage);
    }
  }

  String _rupiah(dynamic amount) {
    final value = int.tryParse(amount?.toString() ?? '') ?? 0;
    return value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  bool _sudahBayarTahunan(dynamic statusBulanan) {
    if (statusBulanan is! List || statusBulanan.length != 12) return false;
    return statusBulanan.every(
      (status) => status is Map && status['sudah_bayar'] == true,
    );
  }

  Widget _badgeStatusPembayaran(bool sudahBayar) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: sudahBayar ? const Color(0xFFDCFCE7) : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        sudahBayar ? 'Sudah bayar' : 'Belum bayar',
        style: TextStyle(
          color: sudahBayar ? Colors.green.shade800 : Colors.amber.shade900,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _ambilData(page: _currentPage),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _ambilData(page: _currentPage),
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_bolehKelola) ...[
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kelola iuran dan hubungkan dengan kegiatan yang disetujui.',
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _bukaForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah'),
                ),
              ],
            ),
            if (_kegiatanDisetujui.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text(
                'Kegiatan disetujui',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ..._kegiatanDisetujui.map((kegiatan) {
                final id = int.tryParse(kegiatan['id']?.toString() ?? '');
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.event_available_outlined),
                    ),
                    title: Text(kegiatan['nama_kegiatan']?.toString() ?? ''),
                    subtitle: const Text('Belum terhubung ke iuran'),
                    trailing: const Icon(Icons.add_circle_outline),
                    onTap: id == null ? null : () => _bukaForm(kegiatanId: id),
                  ),
                );
              }),
            ],
            const SizedBox(height: 18),
          ],
          Text(
            _bolehKelola ? 'Daftar iuran' : 'Iuran untuk gang Anda',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          _buildFilter(),
          const SizedBox(height: 8),
          if (_iurans.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(22),
                child: Center(
                  child: Text('Tidak ada iuran yang sesuai filter.'),
                ),
              ),
            )
          else
            ..._iurans.map((iuran) {
              final kegiatan = iuran['kegiatan'];
              final totalIuran = iuran['total_iuran'];
              final totalTerkumpul = iuran['total_terkumpul'];
              final nominalBulanan = iuran['nominal_per_bulan'];
              final iuranSampah =
                  iuran['jenis_iuran'] == 'sampah' || nominalBulanan != null;
              final tahunDariApi = iuran['tahun']?.toString();
              final tahunIuran = tahunDariApi == null || tahunDariApi.isEmpty
                  ? DateTime.now().year.toString()
                  : tahunDariApi;
              final namaIuran = iuran['nama_iuran']?.toString() ?? '';
              final namaKegiatan = kegiatan is Map
                  ? kegiatan['nama_kegiatan']?.toString()
                  : iuran['kegiatan_custom']?.toString();
              return Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          iuranSampah ? '$namaIuran $tahunIuran' : namaIuran,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (iuranSampah) ...[
                        const SizedBox(width: 8),
                        _badgeStatusPembayaran(
                          _sudahBayarTahunan(
                            iuran['status_pembayaran_bulanan_anda'],
                          ),
                        ),
                      ],
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      '${iuran['tujuan_iuran'] ?? ''}\n'
                      '${iuran['gang'] ?? ''}'
                      '${namaKegiatan == null ? '' : ' • $namaKegiatan'}\n'
                      '${iuranSampah ? 'Status pembayaran tahun $tahunIuran' : 'Aktual terkumpul: ${totalTerkumpul == null ? 'Belum diinput' : 'Rp ${_rupiah(totalTerkumpul)}'}'}',
                    ),
                  ),
                  isThreeLine: true,
                  trailing: Text(
                    nominalBulanan != null
                        ? 'Rp ${_rupiah(nominalBulanan)} / bulan'
                        : totalIuran == null
                        ? 'Belum ditentukan'
                        : 'Rp ${_rupiah(totalIuran)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  onTap: () => _bukaDetail(iuran),
                ),
              );
            }),
          if (_lastPage > 1)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: _currentPage > 1
                      ? () => _ambilData(page: _currentPage - 1)
                      : null,
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'Halaman sebelumnya',
                ),
                Text('Halaman $_currentPage dari $_lastPage'),
                IconButton(
                  onPressed: _currentPage < _lastPage
                      ? () => _ambilData(page: _currentPage + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'Halaman berikutnya',
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MainLayout(
      title: 'Iuran',
      selectedMenu: 'iuran',
      pengguna: _penggunaAktual,
      child: _buildBody(),
    );
  }
}
