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

  String get _role => widget.pengguna['role']?.toString() ?? '';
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
          if (value is List && value.isNotEmpty) return value.first.toString();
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
        if (_bolehKelola) DendaRondaService.getNominalDendaRonda(),
      ]);
      final responseDenda = responses[0];
      final dendaData = responseDenda['data'];
      final pengaturanData = _bolehKelola ? responses[1]['data'] : null;
      final metadataData = responseDenda['meta'];
      if (dendaData is! List ||
          (_bolehKelola && pengaturanData is! Map)) {
        throw Exception('Format data denda ronda tidak valid.');
      }

      final denda = dendaData
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final metadata = metadataData is Map
          ? Map<String, dynamic>.from(metadataData)
          : <String, dynamic>{};
      final pengaturan = pengaturanData is Map ? pengaturanData : null;
      final nominal = int.tryParse(pengaturan?['nominal']?.toString() ?? '');
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _denda = denda;
        _nominal = nominal;
        _nominalController.text = nominal?.toString() ?? '';
        _currentPage =
            int.tryParse(metadata['current_page']?.toString() ?? '') ?? page;
        _lastPage = int.tryParse(metadata['last_page']?.toString() ?? '') ?? 1;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted || requestVersion != _requestVersion) return;
      setState(() {
        _errorMessage = _pesanError(error);
        _isLoading = false;
      });
    }
  }

  void _jadwalkanPencarianNama(String _) {
    _filterDebounce?.cancel();
    setState(() {});
    _filterDebounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _ambilData(page: 1);
    });
  }

  Future<void> _ubahFilter({
    int? bulan,
    int? tahun,
    bool hapusBulan = false,
    bool hapusTahun = false,
  }) async {
    _filterDebounce?.cancel();
    setState(() {
      if (hapusBulan || bulan != null) _filterBulan = bulan;
      if (hapusTahun || tahun != null) _filterTahun = tahun;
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

  Widget _buildFilter() {
    final tahunSekarang = DateTime.now().year;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(
              controller: _namaFilterController,
              onChanged: _jadwalkanPencarianNama,
              decoration: InputDecoration(
                labelText: 'Cari nama warga',
                hintText: 'Masukkan nama warga',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _namaFilterController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Hapus pencarian',
                        onPressed: () {
                          _namaFilterController.clear();
                          _jadwalkanPencarianNama('');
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
                      labelText: 'Bulan denda',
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
                    onChanged: (bulan) =>
                        _ubahFilter(bulan: bulan, hapusBulan: bulan == null),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: _filterTahun,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tahun denda',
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
                    onChanged: (tahun) =>
                        _ubahFilter(tahun: tahun, hapusTahun: tahun == null),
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

  Future<void> _simpanNominal() async {
    if (!_formKey.currentState!.validate()) return;
    final nominal = int.tryParse(_nominalController.text.trim());
    if (nominal == null || nominal < 1) {
      setState(() => _errorMessage = 'Masukkan nominal lebih dari nol.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final response = await DendaRondaService.simpanNominalDendaRonda(nominal);
      final data = response['data'];
      if (data is! Map) {
        throw Exception('Format pengaturan nominal denda tidak valid.');
      }
      final nominalTersimpan = int.tryParse(data['nominal']?.toString() ?? '');
      if (nominalTersimpan == null) {
        throw Exception('Nominal denda tidak berhasil disimpan.');
      }

      if (!mounted) return;
      setState(() {
        _nominal = nominalTersimpan;
        _nominalController.text = nominalTersimpan.toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nominal denda otomatis disimpan.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = _pesanError(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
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
      setState(() => _errorMessage = _pesanError(error));
    } finally {
      if (mounted) setState(() => _isChangingStatus = false);
    }
  }

  String _tanggal(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return '-';
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _tanggalWaktuPelunasan(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'Tanggal pelunasan tidak tercatat';
    return '${_tanggal(value)} pukul '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }

  String _rupiah(dynamic amount) {
    final value = int.tryParse(amount?.toString() ?? '') ?? 0;
    return value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  String _labelJadwal(Map<String, dynamic>? jadwal) {
    if (jadwal == null) return 'Jadwal ronda';
    final hari = jadwal['hari'];
    final hariText = hari is List ? hari.join(', ') : '-';
    final waktu =
        '${_formatWaktu(jadwal['waktu_mulai'])} - '
        '${_formatWaktu(jadwal['waktu_selesai'])}';
    return '$hariText • $waktu • ${jadwal['gang'] ?? '-'}';
  }

  String _formatWaktu(dynamic value) {
    final waktu = value?.toString() ?? '';
    return waktu.length < 5 ? '--:--' : waktu.substring(0, 5);
  }

  Widget _buildPengaturanNominal() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nominal denda otomatis',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Nominal ini berlaku untuk semua jadwal. Denda akan dibuat '
                'otomatis bagi peserta terdaftar yang belum hadir setelah '
                'jadwal ronda selesai.',
                style: TextStyle(color: MainLayout.mutedColor, height: 1.4),
              ),
              if (_nominal == null) ...[
                const SizedBox(height: 10),
                const Text(
                  'Atur nominal terlebih dahulu agar denda otomatis dapat dibuat.',
                  style: TextStyle(
                    color: Colors.deepOrange,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextFormField(
                controller: _nominalController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Nominal global (Rp)',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = int.tryParse(value?.trim() ?? '');
                  return amount == null || amount < 1
                      ? 'Masukkan nominal lebih dari nol.'
                      : null;
                },
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _isSaving ? null : _simpanNominal,
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan nominal'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDenda(Map<String, dynamic> denda) {
    final jadwalData = denda['jadwal_ronda'];
    final jadwal = jadwalData is Map
        ? Map<String, dynamic>.from(jadwalData)
        : null;
    final pengguna = denda['pengguna'];
    final sudahBayar = denda['status'] == 'sudah_bayar';
    final id = int.tryParse(denda['id']?.toString() ?? '');

    return Card(
      child: ListTile(
        leading: Icon(
          sudahBayar ? Icons.check_circle_outline : Icons.pending_outlined,
          color: sudahBayar ? Colors.green : Colors.orange,
        ),
        title: Text(pengguna is Map ? pengguna['nama']?.toString() ?? '' : ''),
        subtitle: Text(
          '${_tanggal(denda['tanggal_denda'])} • ${_labelJadwal(jadwal)}\n'
          '${sudahBayar ? 'Sudah bayar' : 'Belum bayar'}'
          '${sudahBayar ? '\nLunas pada ${_tanggalWaktuPelunasan(denda['dibayar_pada'])}' : ''}',
        ),
        isThreeLine: true,
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              'Rp ${_rupiah(denda['nominal'])}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            if (_bolehKelola && !sudahBayar && id != null)
              TextButton(
                onPressed: _isChangingStatus
                    ? null
                    : () => _tandaiSudahBayar(id),
                child: const Text('Tandai lunas'),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dendaBelumLunas = _denda
        .where((denda) => denda['status'] != 'sudah_bayar')
        .toList();
    final riwayatPelunasan = _denda
        .where((denda) => denda['status'] == 'sudah_bayar')
        .toList();

    return MainLayout(
      title: 'Denda Ronda',
      selectedMenu: 'Denda Ronda',
      pengguna: widget.pengguna,
      child: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null && _denda.isEmpty && _nominal == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _ambilData,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _ambilData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  if (_bolehKelola) ...[
                    _buildPengaturanNominal(),
                    const SizedBox(height: 16),
                  ],
                  _buildFilter(),
                  const SizedBox(height: 16),
                  const Text(
                    'Denda belum lunas',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (dendaBelumLunas.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Tidak ada denda yang belum lunas.'),
                      ),
                    )
                  else
                    ...dendaBelumLunas.map(_buildDenda),
                  const SizedBox(height: 16),
                  const Text(
                    'Riwayat pelunasan',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (riwayatPelunasan.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('Belum ada denda yang ditandai lunas.'),
                      ),
                    )
                  else
                    ...riwayatPelunasan.map(_buildDenda),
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
            ),
    );
  }
}
