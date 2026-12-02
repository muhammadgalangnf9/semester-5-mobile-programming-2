import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/api_service.dart';
import '../../core/services/denda_ronda_service.dart';
import '../../layouts/main_layout.dart';

class DendaRondaScreen extends StatefulWidget {
  final Map<String, dynamic> pengguna;

  const DendaRondaScreen({super.key, required this.pengguna});

  @override
  State<DendaRondaScreen> createState() => _DendaRondaScreenState();
}

class _DendaRondaScreenState extends State<DendaRondaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nominalController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isChangingStatus = false;

  String? _errorMessage;

  int? _nominal;
  int _currentPage = 1;
  int _lastPage = 1;
  int _requestVersion = 0;

  int? _filterBulan;
  int? _filterTahun;

  late final TextEditingController _namaFilterController;

  Timer? _filterDebounce;

  List<Map<String, dynamic>> _denda = [];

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

  String get _role =>
      widget.pengguna['role']?.toString() ?? '';

  bool get _bolehKelola => const {
        'warga_pj_iuran_dan_denda_ronda',
        'warga_pj_iuran',
      }.contains(_role);

  bool get _adaFilter =>
      _namaFilterController.text.trim().isNotEmpty ||
      _filterBulan != null ||
      _filterTahun != null;

  @override
  void initState() {
    super.initState();

    _namaFilterController = TextEditingController();

    _ambilData();
  }

  @override
  void dispose() {
    _filterDebounce?.cancel();
    _namaFilterController.dispose();
    _nominalController.dispose();

    super.dispose();
  }

  String _pesanError(Object error) {
    if (error is ApiException) {
      final errors = error.data['errors'];

      if (errors is Map) {
        for (final value in errors.values) {
          if (value is List && value.isNotEmpty) {
            return value.first.toString();
          }
        }
      }
    }

    return error.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _ambilData({int page = 1}) async {
    final requestVersion = ++_requestVersion;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final responses = await Future.wait([
        DendaRondaService.getDendaRonda(
          role: _role,
          page: page,
          nama: _namaFilterController.text,
          bulan: _filterBulan,
          tahun: _filterTahun,
        ),
        if (_bolehKelola)
          DendaRondaService.getNominalDendaRonda(),
      ]);

      final responseDenda = responses[0];

      final dendaData = responseDenda['data'];

      final pengaturanData =
          _bolehKelola ? responses[1]['data'] : null;

      final metadataData = responseDenda['meta'];

      if (dendaData is! List ||
          (_bolehKelola && pengaturanData is! Map)) {
        throw Exception(
          'Format data denda ronda tidak valid.',
        );
      }

      final denda = dendaData
          .whereType<Map>()
          .map(
            (item) => Map<String, dynamic>.from(item),
          )
          .toList();

      final metadata = metadataData is Map
          ? Map<String, dynamic>.from(metadataData)
          : <String, dynamic>{};

      final pengaturan =
          pengaturanData is Map ? pengaturanData : null;

      final nominal = int.tryParse(
        pengaturan?['nominal']?.toString() ?? '',
      );

      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        _denda = denda;
        _nominal = nominal;

        _nominalController.text =
            nominal?.toString() ?? '';

        _currentPage =
            int.tryParse(
              metadata['current_page']?.toString() ?? '',
            ) ??
            page;

        _lastPage =
            int.tryParse(
              metadata['last_page']?.toString() ?? '',
            ) ??
            1;

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestVersion != _requestVersion) {
        return;
      }

      setState(() {
        _errorMessage = _pesanError(error);
        _isLoading = false;
      });
    }
  }

  void _jadwalkanPencarianNama(String _) {
    _filterDebounce?.cancel();

    setState(() {});

    _filterDebounce = Timer(
      const Duration(milliseconds: 350),
      () {
        if (mounted) {
          _ambilData(page: 1);
        }
      },
    );
  }

  Future<void> _ubahFilter({
    int? bulan,
    int? tahun,
    bool hapusBulan = false,
    bool hapusTahun = false,
  }) async {
    _filterDebounce?.cancel();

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
    _filterDebounce?.cancel();

    _namaFilterController.clear();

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
        labelText: 'Bulan denda',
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
        labelText: 'Tahun denda',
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
          children: [
            TextField(
              controller: _namaFilterController,
              onChanged: _jadwalkanPencarianNama,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                labelText: 'Cari nama warga',
                hintText: 'Masukkan nama warga',
                labelStyle: const TextStyle(fontSize: 13),
                hintStyle: const TextStyle(fontSize: 12),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 20,
                ),
                suffixIcon:
                    _namaFilterController.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Hapus pencarian',
                            onPressed: () {
                              _namaFilterController.clear();
                              _jadwalkanPencarianNama('');
                            },
                            icon: const Icon(
                              Icons.close,
                              size: 19,
                            ),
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

  Future<void> _simpanNominal() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final nominal = int.tryParse(
      _nominalController.text.trim(),
    );

    if (nominal == null || nominal < 1) {
      setState(() {
        _errorMessage = 'Masukkan nominal lebih dari nol.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      final response =
          await DendaRondaService.simpanNominalDendaRonda(
        nominal,
      );

      final data = response['data'];

      if (data is! Map) {
        throw Exception(
          'Format pengaturan nominal denda tidak valid.',
        );
      }

      final nominalTersimpan = int.tryParse(
        data['nominal']?.toString() ?? '',
      );

      if (nominalTersimpan == null) {
        throw Exception(
          'Nominal denda tidak berhasil disimpan.',
        );
      }

      if (!mounted) return;

      setState(() {
        _nominal = nominalTersimpan;
        _nominalController.text =
            nominalTersimpan.toString();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Nominal denda otomatis disimpan.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = _pesanError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  Future<void> _tandaiSudahBayar(int id) async {
    setState(() {
      _isChangingStatus = true;
      _errorMessage = null;
    });

    try {
      await DendaRondaService.tandaiSudahBayar(id);

      await _ambilData(page: _currentPage);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _errorMessage = _pesanError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isChangingStatus = false;
        });
      }
    }
  }

  String _tanggal(dynamic value) {
    final date = DateTime.tryParse(
      value?.toString() ?? '',
    );

    if (date == null) return '-';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _tanggalWaktuPelunasan(dynamic value) {
    final date = DateTime.tryParse(
      value?.toString() ?? '',
    );

    if (date == null) {
      return 'Tanggal pelunasan tidak tercatat';
    }

    return '${_tanggal(value)} pukul '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String _rupiah(dynamic amount) {
    final value =
        int.tryParse(amount?.toString() ?? '') ?? 0;

    return value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  String _labelJadwal(
    Map<String, dynamic>? jadwal,
  ) {
    if (jadwal == null) return 'Jadwal ronda';

    final hari = jadwal['hari'];

    final hariText =
        hari is List ? hari.join(', ') : '-';

    final waktu =
        '${_formatWaktu(jadwal['waktu_mulai'])} - '
        '${_formatWaktu(jadwal['waktu_selesai'])}';

    return '$hariText • $waktu • ${jadwal['gang'] ?? '-'}';
  }

  String _formatWaktu(dynamic value) {
    final waktu = value?.toString() ?? '';

    return waktu.length < 5
        ? '--:--'
        : waktu.substring(0, 5);
  }

  Widget _buildPengaturanNominal() {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(
                    Icons.settings_outlined,
                    size: 19,
                    color: Color(0xFF0F766E),
                  ),
                  SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Nominal denda otomatis',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 7),

              const Text(
                'Nominal berlaku untuk semua jadwal. Denda dibuat otomatis '
                'bagi peserta terdaftar yang belum hadir setelah jadwal '
                'ronda selesai.',
                style: TextStyle(
                  color: MainLayout.mutedColor,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),

              if (_nominal == null) ...[
                const SizedBox(height: 8),
                const Text(
                  'Atur nominal terlebih dahulu agar denda otomatis dapat dibuat.',
                  style: TextStyle(
                    color: Colors.deepOrange,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],

              const SizedBox(height: 10),

              TextFormField(
                controller: _nominalController,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Nominal global (Rp)',
                  labelStyle: TextStyle(fontSize: 13),
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                ),
                validator: (value) {
                  final amount = int.tryParse(
                    value?.trim() ?? '',
                  );

                  return amount == null || amount < 1
                      ? 'Masukkan nominal lebih dari nol.'
                      : null;
                },
              ),

              const SizedBox(height: 10),

              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed:
                      _isSaving ? null : _simpanNominal,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: 11,
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          'Simpan nominal',
                          style: TextStyle(fontSize: 12),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDenda(
    Map<String, dynamic> denda,
  ) {
    final jadwalData = denda['jadwal_ronda'];

    final jadwal = jadwalData is Map
        ? Map<String, dynamic>.from(jadwalData)
        : null;

    final pengguna = denda['pengguna'];

    final namaWarga = pengguna is Map
        ? pengguna['nama']?.toString() ?? ''
        : '';

    final sudahBayar =
        denda['status'] == 'sudah_bayar';

    final id = int.tryParse(
      denda['id']?.toString() ?? '',
    );

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: sudahBayar
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    sudahBayar
                        ? Icons.check_circle_outline
                        : Icons.pending_outlined,
                    color: sudahBayar
                        ? Colors.green.shade700
                        : Colors.orange.shade800,
                    size: 20,
                  ),
                ),

                const SizedBox(width: 10),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        namaWarga,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _tanggal(denda['tanggal_denda']),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 8),

                Text(
                  'Rp ${_rupiah(denda['nominal'])}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F766E),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 9),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Jadwal ronda',
                    style: TextStyle(
                      fontSize: 10,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _labelJadwal(jadwal),
                    style: const TextStyle(
                      fontSize: 11,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 8),

            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: sudahBayar
                        ? const Color(0xFFDCFCE7)
                        : const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    sudahBayar
                        ? 'Sudah bayar'
                        : 'Belum bayar',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: sudahBayar
                          ? Colors.green.shade800
                          : Colors.amber.shade900,
                    ),
                  ),
                ),
                const Spacer(),
                if (_bolehKelola &&
                    !sudahBayar &&
                    id != null)
                  TextButton.icon(
                    onPressed: _isChangingStatus
                        ? null
                        : () => _tandaiSudahBayar(id),
                    style: TextButton.styleFrom(
                      visualDensity:
                          VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                      ),
                    ),
                    icon: const Icon(
                      Icons.check_circle_outline,
                      size: 16,
                    ),
                    label: const Text(
                      'Tandai lunas',
                      style: TextStyle(fontSize: 11),
                    ),
                  ),
              ],
            ),

            if (sudahBayar) ...[
              const SizedBox(height: 4),
              Text(
                'Lunas pada ${_tanggalWaktuPelunasan(denda['dibayar_pada'])}',
                style: const TextStyle(
                  fontSize: 10,
                  color: Color(0xFF64748B),
                ),
              ),
            ],
          ],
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
                ? () => _ambilData(
                      page: _currentPage - 1,
                    )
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
                ? () => _ambilData(
                      page: _currentPage + 1,
                    )
                : null,
            icon: const Icon(Icons.chevron_right),
            tooltip: 'Halaman berikutnya',
          ),
        ],
      ),
    );
  }

  Widget _buildDaftarDenda(
    List<Map<String, dynamic>> daftar,
    String pesanKosong,
  ) {
    if (daftar.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: Text(
              pesanKosong,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
      );
    }

    return Column(
      children: daftar.map(_buildDenda).toList(),
    );
  }

  Widget _buildBody() {
    if (_isLoading && _denda.isEmpty && _nominal == null) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_errorMessage != null &&
        _denda.isEmpty &&
        _nominal == null) {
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
                onPressed: _ambilData,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final dendaBelumLunas = _denda
        .where(
          (denda) => denda['status'] != 'sudah_bayar',
        )
        .toList();

    final riwayatPelunasan = _denda
        .where(
          (denda) => denda['status'] == 'sudah_bayar',
        )
        .toList();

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
              const LinearProgressIndicator(
                minHeight: 2,
              ),

            if (_errorMessage != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(
                  12,
                  8,
                  12,
                  0,
                ),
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
                onRefresh: _ambilData,
                child: ListView(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 12,
                  ),
                  children: [
                    if (_bolehKelola) ...[
                      _buildPengaturanNominal(),
                      const SizedBox(height: 12),
                    ],

                    _buildFilter(width),

                    const SizedBox(height: 14),

                    const Text(
                      'Denda belum lunas',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 7),

                    _buildDaftarDenda(
                      dendaBelumLunas,
                      'Tidak ada denda yang belum lunas.',
                    ),

                    const SizedBox(height: 14),

                    const Text(
                      'Riwayat pelunasan',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 7),

                    _buildDaftarDenda(
                      riwayatPelunasan,
                      'Belum ada denda yang ditandai lunas.',
                    ),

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
      title: 'Denda Ronda',
      selectedMenu: 'Denda Ronda',
      pengguna: widget.pengguna,
      child: _buildBody(),
    );
  }
}
