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

  bool get _bolehKelola =>
      _role == 'warga_pj_iuran_dan_denda_ronda';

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
            int.tryParse(metadata['current_page']?.toString() ?? '') ??
                page;

        _lastPage =
            int.tryParse(metadata['last_page']?.toString() ?? '') ?? 1;

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestVersion != _requestVersion) return;

      setState(() {
        _errorMessage =
            error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  void _jadwalkanPencarian(String _) {
    _searchDebounce?.cancel();

    setState(() {});

    _searchDebounce = Timer(
      const Duration(milliseconds: 350),
      () {
        if (mounted) _ambilData(page: 1);
      },
    );
  }

  Future<void> _ubahFilter({
    int? bulan,
    int? tahun,
    bool hapusBulan = false,
    bool hapusTahun = false,
  }) async {
    _searchDebounce?.cancel();

    setState(() {
      if (hapusBulan || bulan != null) {
        _filterBulan = bulan;
      }

      if (hapusTahun || tahun != null) {
        _filterTahun = tahun;
      }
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

  Widget _buildFilter(double width) {
    final tahunSekarang = DateTime.now().year;

    final filterBulan = DropdownButtonFormField<int?>(
      initialValue: _filterBulan,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Bulan dibuat',
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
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
            child: Text(
              _namaBulan[index],
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
      onChanged: (bulan) => _ubahFilter(
        bulan: bulan,
        hapusBulan: bulan == null,
      ),
    );

    final filterTahun = DropdownButtonFormField<int?>(
      initialValue: _filterTahun,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Tahun dibuat',
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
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
            child: Text(
              (tahunSekarang - index).toString(),
            ),
          ),
        ),
      ],
      onChanged: (tahun) => _ubahFilter(
        tahun: tahun,
        hapusTahun: tahun == null,
      ),
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _searchController,
              onChanged: _jadwalkanPencarian,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Cari iuran',
                hintText: 'Nama iuran atau kegiatan',
                labelStyle: const TextStyle(fontSize: 13),
                hintStyle: const TextStyle(fontSize: 12),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 20,
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _searchController.clear();
                          _jadwalkanPencarian('');
                        },
                        icon: const Icon(Icons.close, size: 19),
                      ),
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
              ),
            ),
            const SizedBox(height: 9),

            if (width < 360) ...[
              filterBulan,
              const SizedBox(height: 8),
              filterTahun,
            ] else
              Row(
                children: [
                  Expanded(child: filterBulan),
                  const SizedBox(width: 8),
                  Expanded(child: filterTahun),
                ],
              ),

            if (_adaFilter)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _bersihkanFilter,
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                    ),
                  ),
                  icon: const Icon(
                    Icons.filter_alt_off_outlined,
                    size: 17,
                  ),
                  label: const Text(
                    'Bersihkan filter',
                    style: TextStyle(fontSize: 12),
                  ),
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

  Future<void> _bukaDetail(
    Map<String, dynamic> iuran,
  ) async {
    final tersimpan = await Navigator.pushNamed(
      context,
      '/detail-iuran',
      arguments: {
        'iuranId': iuran['id'],
        'role': _role,
      },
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
    if (statusBulanan is! List ||
        statusBulanan.length != 12) {
      return false;
    }

    return statusBulanan.every(
      (status) =>
          status is Map && status['sudah_bayar'] == true,
    );
  }

  Widget _badgeStatusPembayaran(bool sudahBayar) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 7,
        vertical: 3,
      ),
      decoration: BoxDecoration(
        color: sudahBayar
            ? const Color(0xFFDCFCE7)
            : const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        sudahBayar ? 'Sudah bayar' : 'Belum bayar',
        style: TextStyle(
          color: sudahBayar
              ? Colors.green.shade800
              : Colors.amber.shade900,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildHeaderPengelola() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const Expanded(
          child: Text(
            'Kelola iuran dan hubungkan dengan kegiatan yang disetujui.',
            style: TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton.icon(
          onPressed: () => _bukaForm(),
          style: FilledButton.styleFrom(
            visualDensity: VisualDensity.compact,
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 9,
            ),
          ),
          icon: const Icon(Icons.add, size: 17),
          label: const Text(
            'Tambah',
            style: TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }

  Widget _buildKegiatanDisetujui(
    Map<String, dynamic> kegiatan,
  ) {
    final id = int.tryParse(
      kegiatan['id']?.toString() ?? '',
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 7),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: id == null
            ? null
            : () => _bukaForm(kegiatanId: id),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 10,
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.event_available_outlined,
                  color: Color(0xFF15803D),
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kegiatan['nama_kegiatan']?.toString() ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Belum terhubung ke iuran',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.add_circle_outline,
                size: 20,
                color: Color(0xFF64748B),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKartuIuran(
    Map<String, dynamic> iuran,
  ) {
    final kegiatan = iuran['kegiatan'];
    final totalIuran = iuran['total_iuran'];
    final totalTerkumpul = iuran['total_terkumpul'];
    final nominalBulanan = iuran['nominal_per_bulan'];

    final iuranSampah =
        iuran['jenis_iuran'] == 'sampah' ||
        nominalBulanan != null;

    final tahunDariApi = iuran['tahun']?.toString();

    final tahunIuran =
        tahunDariApi == null || tahunDariApi.isEmpty
            ? DateTime.now().year.toString()
            : tahunDariApi;

    final namaIuran =
        iuran['nama_iuran']?.toString() ?? '';

    final namaKegiatan = kegiatan is Map
        ? kegiatan['nama_kegiatan']?.toString()
        : iuran['kegiatan_custom']?.toString();

    final nominalText = nominalBulanan != null
        ? 'Rp ${_rupiah(nominalBulanan)} / bulan'
        : totalIuran == null
            ? 'Belum ditentukan'
            : 'Rp ${_rupiah(totalIuran)}';

    final informasiTambahan = iuranSampah
        ? 'Status pembayaran tahun $tahunIuran'
        : 'Aktual terkumpul: ${totalTerkumpul == null ? 'Belum diinput' : 'Rp ${_rupiah(totalTerkumpul)}'}';

    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _bukaDetail(iuran),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      iuranSampah
                          ? '$namaIuran $tahunIuran'
                          : namaIuran,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (iuranSampah) ...[
                    const SizedBox(width: 7),
                    _badgeStatusPembayaran(
                      _sudahBayarTahunan(
                        iuran[
                          'status_pembayaran_bulanan_anda'
                        ],
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 7),

              Text(
                iuran['tujuan_iuran']?.toString() ?? '',
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF475569),
                ),
              ),

              const SizedBox(height: 3),

              Wrap(
                spacing: 5,
                runSpacing: 3,
                children: [
                  Text(
                    iuran['gang']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  if (namaKegiatan != null &&
                      namaKegiatan.isNotEmpty)
                    Text(
                      '• $namaKegiatan',
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 9),
              const Divider(height: 1),
              const SizedBox(height: 8),

              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      informasiTambahan,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      nominalText,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              const Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Lihat detail  ›',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPagination() {
    if (_lastPage <= 1) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: _currentPage > 1
                ? () => _ambilData(page: _currentPage - 1)
                : null,
            icon: const Icon(Icons.chevron_left),
            tooltip: 'Halaman sebelumnya',
          ),
          Text(
            'Halaman $_currentPage dari $_lastPage',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            onPressed: _currentPage < _lastPage
                ? () => _ambilData(page: _currentPage + 1)
                : null,
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Halaman berikutnya',
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _iurans.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null && _iurans.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
              ),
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final horizontalPadding = width < 400
            ? 10.0
            : width < 700
                ? 14.0
                : 20.0;

        return Column(
          children: [
            if (_isLoading)
              const LinearProgressIndicator(minHeight: 2),

            if (_errorMessage != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: Color(0xFFB91C1C),
                    fontSize: 12,
                  ),
                ),
              ),

            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _ambilData(
                  page: _currentPage,
                ),
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 12,
                  ),
                  children: [
                    if (_bolehKelola) ...[
                      _buildHeaderPengelola(),

                      if (_kegiatanDisetujui.isNotEmpty) ...[
                        const SizedBox(height: 15),
                        const Text(
                          'Kegiatan disetujui',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 7),
                        ..._kegiatanDisetujui.map(
                          _buildKegiatanDisetujui,
                        ),
                      ],

                      const SizedBox(height: 14),
                    ],

                    Text(
                      _bolehKelola
                          ? 'Daftar iuran'
                          : 'Iuran untuk gang Anda',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 8),

                    _buildFilter(width),

                    const SizedBox(height: 9),

                    if (_iurans.isEmpty)
                      const Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: Center(
                            child: Text(
                              'Tidak ada iuran yang sesuai filter.',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 12),
                            ),
                          ),
                        ),
                      )
                    else
                      ..._iurans.map(_buildKartuIuran),

                    _buildPagination(),
                  ],
                ),
              ),
            ),
          ],
        );
      },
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
