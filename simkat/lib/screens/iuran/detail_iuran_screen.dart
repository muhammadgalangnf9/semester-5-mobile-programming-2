import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/iuran_service.dart';

class DetailIuranScreen extends StatefulWidget {
  final int iuranId;
  final String role;

  const DetailIuranScreen({
    super.key,
    required this.iuranId,
    required this.role,
  });

  @override
  State<DetailIuranScreen> createState() => _DetailIuranScreenState();
}

class _DetailIuranScreenState extends State<DetailIuranScreen> {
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
  static const List<String> _singkatanBulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  bool _isLoading = true;
  bool _isSavingAktual = false;
  bool _isLoadingPembayaranSampah = false;
  bool _isUpdatingPembayaranSampah = false;
  String? _errorMessage;
  String? _errorAktual;
  String? _errorPembayaranSampah;
  Map<String, dynamic>? _iuran;
  Map<String, dynamic>? _dataPembayaranSampah;
  final _aktualController = TextEditingController();
  int? _penggunaPembayaranId;
  String? _periodePembayaranSedangDiubah;

  bool get _bolehKelola => widget.role == 'warga_pj_iuran_dan_denda_ronda';
  int get _tahunIuran =>
      int.tryParse(_iuran?['tahun']?.toString() ?? '') ?? DateTime.now().year;

  bool _isIuranSampah(Map<dynamic, dynamic> iuran) =>
      iuran['jenis_iuran'] == 'sampah' || iuran['nominal_per_bulan'] != null;

  @override
  void initState() {
    super.initState();
    _ambilDetail();
  }

  @override
  void dispose() {
    _aktualController.dispose();
    super.dispose();
  }

  Future<void> _ambilDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final response = await IuranService.getDetailIuran(
        widget.iuranId,
        role: widget.role,
      );
      final data = response['data'];
      if (data is! Map) {
        throw Exception('Format detail iuran tidak valid.');
      }
      final iuran = Map<String, dynamic>.from(data);
      if (!mounted) return;
      setState(() {
        _iuran = iuran;
        _aktualController.text = data['total_terkumpul']?.toString() ?? '';
        _isLoading = false;
      });
      if (_bolehKelola && _isIuranSampah(iuran)) {
        await _ambilPembayaranSampah();
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  String _rupiah(dynamic amount) {
    final value = int.tryParse(amount?.toString() ?? '') ?? 0;
    return value.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => '.',
    );
  }

  List<Map<String, dynamic>> _daftarStatusBulanan(dynamic value) {
    if (value is! List) return [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> _ambilPembayaranSampah({bool tampilkanMemuat = true}) async {
    final id = int.tryParse(_iuran?['id']?.toString() ?? '');
    if (id == null) return;

    if (tampilkanMemuat) {
      setState(() {
        _isLoadingPembayaranSampah = true;
        _errorPembayaranSampah = null;
      });
    }

    try {
      final response = await IuranService.getPembayaranSampah(id);
      final data = response['data'];
      if (data is! Map || data['blok'] is! List || data['bulan'] is! List) {
        throw Exception('Format daftar pembayaran iuran sampah tidak valid.');
      }
      if (!mounted) return;
      setState(() {
        _dataPembayaranSampah = Map<String, dynamic>.from(data);
        _isLoadingPembayaranSampah = false;
        _errorPembayaranSampah = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingPembayaranSampah = false;
        _errorPembayaranSampah = error.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });
    }
  }

  Future<void> _ubahPembayaranSampah(
    int penggunaId,
    String periode,
    bool dibayar,
  ) async {
    final iuranId = int.tryParse(_iuran?['id']?.toString() ?? '');
    if (iuranId == null) return;

    setState(() {
      _isUpdatingPembayaranSampah = true;
      _penggunaPembayaranId = penggunaId;
      _periodePembayaranSedangDiubah = periode;
      _errorPembayaranSampah = null;
    });
    try {
      await IuranService.ubahPembayaranSampah(
        iuranId: iuranId,
        penggunaId: penggunaId,
        periode: periode,
        dibayar: dibayar,
      );
      await _ambilPembayaranSampah(tampilkanMemuat: false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorPembayaranSampah = error.toString().replaceFirst(
          'Exception: ',
          '',
        );
      });
    } finally {
      if (mounted) {
        setState(() {
          _isUpdatingPembayaranSampah = false;
          _penggunaPembayaranId = null;
          _periodePembayaranSedangDiubah = null;
        });
      }
    }
  }

  Future<void> _simpanAktual() async {
    final total = int.tryParse(_aktualController.text.trim());
    if (total == null || total < 0) {
      setState(() => _errorAktual = 'Masukkan jumlah nol atau lebih.');
      return;
    }

    setState(() {
      _isSavingAktual = true;
      _errorAktual = null;
    });
    try {
      await IuranService.simpanAktual(widget.iuranId, total);
      if (!mounted) return;
      setState(() => _isSavingAktual = false);
      await _ambilDetail();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorAktual = error.toString().replaceFirst('Exception: ', '');
        _isSavingAktual = false;
      });
    }
  }

  Future<void> _edit() async {
    final tersimpan = await Navigator.pushNamed(
      context,
      '/form-iuran',
      arguments: {'iuran': _iuran},
    );
    if (tersimpan == true && mounted) {
      await _ambilDetail();
      if (mounted) Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Iuran')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _ambilDetail,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : _buildDetail(),
    );
  }

  Widget _buildDetail() {
    final iuran = _iuran!;
    final iuranSampah = _isIuranSampah(iuran);
    final kegiatan = iuran['kegiatan'];
    final namaKegiatan = kegiatan is Map
        ? kegiatan['nama_kegiatan']?.toString()
        : iuran['kegiatan_custom']?.toString();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          children: [
            const CircleAvatar(
              radius: 25,
              child: Icon(Icons.payments_outlined),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                iuran['nama_iuran']?.toString() ?? '',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (_bolehKelola)
              IconButton(
                tooltip: 'Edit iuran',
                onPressed: _edit,
                icon: const Icon(Icons.edit_outlined),
              ),
          ],
        ),
        const SizedBox(height: 24),
        if (!iuranSampah)
          _detailBaris(
            'Target total iuran',
            iuran['total_iuran'] == null
                ? 'Belum ditentukan'
                : 'Rp ${_rupiah(iuran['total_iuran'])}',
          ),
        if (iuran['nominal_per_bulan'] != null)
          _detailBaris(
            'Nominal iuran sampah per bulan',
            'Rp ${_rupiah(iuran['nominal_per_bulan'])}',
          ),
        if (iuranSampah)
          _buildPembayaranSampah()
        else if (iuran['total_terkumpul'] == null && _bolehKelola)
          _formAktual()
        else
          _detailBaris(
            'Aktual hasil iuran',
            iuran['total_terkumpul'] == null
                ? 'Belum diinput'
                : 'Rp ${_rupiah(iuran['total_terkumpul'])}',
          ),
        _detailBaris('Tujuan iuran', iuran['tujuan_iuran']?.toString() ?? '-'),
        _detailBaris('Cakupan gang', iuran['gang']?.toString() ?? '-'),
        _detailBaris('Kegiatan terkait', namaKegiatan ?? 'Tidak ada'),
        if ((iuran['deskripsi']?.toString() ?? '').isNotEmpty)
          _detailBaris('Deskripsi', iuran['deskripsi'].toString()),
      ],
    );
  }

  Widget _buildPembayaranSampah() {
    if (!_bolehKelola) {
      final statusBulanan = _daftarStatusBulanan(
        _iuran?['status_pembayaran_bulanan_anda'],
      );
      final sudahBayar =
          statusBulanan.length == 12 &&
          statusBulanan.every((status) => status['sudah_bayar'] == true);
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Status pembayaran tahun $_tahunIuran',
                style: const TextStyle(color: Color(0xFF64748B)),
              ),
              const SizedBox(height: 8),
              if (sudahBayar) _badgeSudahBayar(),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: statusBulanan.map(_badgeBulan).toList(),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLoadingPembayaranSampah) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    if (_errorPembayaranSampah != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _errorPembayaranSampah!,
                style: const TextStyle(color: Colors.red),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _ambilPembayaranSampah,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final data = _dataPembayaranSampah;
    final blok = data?['blok'];
    final daftarBlok = blok is List
        ? blok.whereType<Map>().map((item) => Map<String, dynamic>.from(item))
        : <Map<String, dynamic>>[];
    final jumlahLunas =
        int.tryParse(data?['jumlah_lunas']?.toString() ?? '') ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pembayaran iuran sampah tahun $_tahunIuran',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Pilih status setiap bulan untuk tiap rumah. Kartu tahunan '
                  'baru lunas setelah seluruh 12 bulan dibayar.',
                ),
                const SizedBox(height: 12),
                Text('Pembayaran bulanan lunas: $jumlahLunas'),
                const SizedBox(height: 4),
                Text(
                  'Total terkumpul sepanjang tahun: Rp '
                  '${_rupiah(data?['total_terkumpul'])}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ),
        if (daftarBlok.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Belum ada warga aktif pada cakupan gang ini.'),
            ),
          )
        else
          ...daftarBlok.map(_buildBlokPembayaran),
      ],
    );
  }

  Widget _badgeSudahBayar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFDCFCE7),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        'Sudah bayar',
        style: TextStyle(
          color: Colors.green.shade800,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _badgeBulan(Map<String, dynamic> status, {int? penggunaId}) {
    final bulan = int.tryParse(status['bulan']?.toString() ?? '');
    if (bulan == null || bulan < 1 || bulan > 12) {
      return const SizedBox.shrink();
    }

    final sudahBayar = status['sudah_bayar'] == true;
    final periode = status['periode']?.toString() ?? '';
    final labelStatus = sudahBayar ? 'Sudah bayar' : 'Belum bayar';
    final sedangDiubah =
        _isUpdatingPembayaranSampah &&
        penggunaId == _penggunaPembayaranId &&
        periode == _periodePembayaranSedangDiubah;

    return Tooltip(
      message: '${_namaBulan[bulan - 1]}: $labelStatus',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap:
            penggunaId == null || periode.isEmpty || _isUpdatingPembayaranSampah
            ? null
            : () => _ubahPembayaranSampah(penggunaId, periode, !sudahBayar),
        child: Container(
          width: 68,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: sudahBayar
              ? BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(8),
                )
              : null,
          child: sedangDiubah
              ? const SizedBox(
                  height: 27,
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : sudahBayar
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _singkatanBulan[bulan - 1],
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Sudah bayar',
                      style: TextStyle(
                        color: Colors.green.shade800,
                        fontSize: 9,
                      ),
                    ),
                  ],
                )
              : SizedBox(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _singkatanBulan[bulan - 1],
                        style: const TextStyle(
                          color: Color(0xFF64748B),
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Text(
                        'Belum bayar',
                        style: TextStyle(color: Color(0xFF64748B), fontSize: 9),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildBlokPembayaran(Map<String, dynamic> blok) {
    final warga = blok['warga'];
    final daftarWarga = warga is List
        ? warga.whereType<Map>().map((item) => Map<String, dynamic>.from(item))
        : <Map<String, dynamic>>[];

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Text(
              '${blok['blok'] ?? 'Blok belum diatur'} • ${daftarWarga.length} rumah',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          ...daftarWarga.map((warga) {
            final id = int.tryParse(warga['id']?.toString() ?? '');
            final statusBulanan = _daftarStatusBulanan(warga['status_bulanan']);
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    warga['nama']?.toString() ?? 'Nama tidak tersedia',
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  if ((warga['gang']?.toString() ?? '').isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      warga['gang'].toString(),
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: statusBulanan
                        .map((status) => _badgeBulan(status, penggunaId: id))
                        .toList(),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _formAktual() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Masukkan aktual hasil iuran',
              style: TextStyle(
                color: Color(0xFF1E293B),
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _aktualController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Jumlah terkumpul (Rp)',
                border: OutlineInputBorder(),
              ),
            ),
            if (_errorAktual != null) ...[
              const SizedBox(height: 8),
              Text(_errorAktual!, style: const TextStyle(color: Colors.red)),
            ],
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _isSavingAktual ? null : _simpanAktual,
              child: _isSavingAktual
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Simpan aktual'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailBaris(String judul, String nilai) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(judul, style: const TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 6),
            Text(
              nilai,
              style: const TextStyle(
                color: Color(0xFF1E293B),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
