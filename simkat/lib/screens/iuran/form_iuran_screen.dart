import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/services/iuran_service.dart';

class FormIuranScreen extends StatefulWidget {
  final Map<String, dynamic>? iuran;
  final int? kegiatanId;

  const FormIuranScreen({super.key, this.iuran, this.kegiatanId});

  @override
  State<FormIuranScreen> createState() => _FormIuranScreenState();
}

class _FormIuranScreenState extends State<FormIuranScreen> {
  static const _pilihanCustom = 'custom';
  static const _jenisSampah = 'sampah';

  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _deskripsiController = TextEditingController();
  final _tujuanController = TextEditingController();
  final _totalController = TextEditingController();
  final _totalTerkumpulController = TextEditingController();
  final _nominalBulananController = TextEditingController();
  final _tahunController = TextEditingController(
    text: DateTime.now().year.toString(),
  );
  final _kegiatanCustomController = TextEditingController();

  bool _isLoading = true;
  bool _isSaving = false;
  String? _errorMessage;
  String? _gang;
  String? _kegiatanId;
  String _jenisIuran = 'kegiatan';
  List<String> _gangs = [];
  List<Map<String, dynamic>> _kegiatan = [];

  bool get _isEdit => widget.iuran != null;

  @override
  void initState() {
    super.initState();
    final iuran = widget.iuran;
    if (iuran != null) {
      _namaController.text = iuran['nama_iuran']?.toString() ?? '';
      _deskripsiController.text = iuran['deskripsi']?.toString() ?? '';
      _tujuanController.text = iuran['tujuan_iuran']?.toString() ?? '';
      _totalController.text = iuran['total_iuran']?.toString() ?? '';
      _totalTerkumpulController.text =
          iuran['total_terkumpul']?.toString() ?? '';
      _nominalBulananController.text =
          iuran['nominal_per_bulan']?.toString() ?? '';
      _tahunController.text =
          iuran['tahun']?.toString() ?? DateTime.now().year.toString();
      final jenisIuranTersimpan = iuran['jenis_iuran']?.toString();
      _jenisIuran =
          jenisIuranTersimpan == _jenisSampah ||
              iuran['nominal_per_bulan'] != null
          ? _jenisSampah
          : jenisIuranTersimpan ??
                (iuran['kegiatan_custom']?.toString().isNotEmpty == true
                    ? 'custom'
                    : 'kegiatan');
      _kegiatanCustomController.text =
          iuran['kegiatan_custom']?.toString() ?? '';
      _gang = iuran['gang']?.toString();
      _kegiatanId =
          iuran['kegiatan_id']?.toString() ??
          (_kegiatanCustomController.text.isNotEmpty ? _pilihanCustom : null);
    } else {
      _kegiatanId = widget.kegiatanId?.toString();
    }
    _ambilOpsi();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _deskripsiController.dispose();
    _tujuanController.dispose();
    _totalController.dispose();
    _totalTerkumpulController.dispose();
    _nominalBulananController.dispose();
    _tahunController.dispose();
    _kegiatanCustomController.dispose();
    super.dispose();
  }

  Future<void> _ambilOpsi() async {
    try {
      final response = await IuranService.getOpsiIuran();
      final data = response['data'];
      if (data is! Map) {
        throw Exception('Format opsi iuran tidak valid.');
      }
      final gangs = data['gang'];
      final kegiatan = data['kegiatan_disetujui'];
      if (gangs is! List || kegiatan is! List) {
        throw Exception('Daftar gang atau kegiatan tidak valid.');
      }

      final daftarKegiatan = kegiatan
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
      final terkait = widget.iuran?['kegiatan'];
      if (terkait is Map) {
        final kegiatanTerkait = Map<String, dynamic>.from(terkait);
        final idTerkait = widget.iuran?['kegiatan_id']?.toString();
        if (!daftarKegiatan.any(
          (item) => item['id']?.toString() == idTerkait,
        )) {
          daftarKegiatan.insert(0, kegiatanTerkait);
        }
      }

      if (!mounted) return;
      setState(() {
        _gangs = gangs.map((item) => item.toString()).toList();
        _kegiatan = daftarKegiatan;
        if (_gang != null && !_gangs.contains(_gang)) _gang = null;
        if (_kegiatanId != null &&
            _kegiatanId != _pilihanCustom &&
            !_kegiatan.any((item) => item['id']?.toString() == _kegiatanId)) {
          _kegiatanId = null;
        }
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _simpan() async {
    if (!_formKey.currentState!.validate()) return;
    final totalText = _totalController.text.trim();
    final total = totalText.isEmpty ? null : int.tryParse(totalText);
    if (totalText.isNotEmpty && (total == null || total < 1)) {
      setState(() => _errorMessage = 'Total iuran harus berupa angka bulat.');
      return;
    }
    final totalTerkumpulText = _totalTerkumpulController.text.trim();
    final totalTerkumpul = totalTerkumpulText.isEmpty
        ? null
        : int.tryParse(totalTerkumpulText);
    if (_isEdit && totalTerkumpulText.isNotEmpty && totalTerkumpul == null) {
      setState(() => _errorMessage = 'Aktual iuran harus berupa angka bulat.');
      return;
    }
    final nominalBulananText = _nominalBulananController.text.trim();
    final nominalBulanan = nominalBulananText.isEmpty
        ? null
        : int.tryParse(nominalBulananText);
    if (_jenisIuran == _jenisSampah &&
        (nominalBulanan == null || nominalBulanan < 1)) {
      setState(
        () => _errorMessage = 'Nominal iuran sampah per bulan wajib diisi.',
      );
      return;
    }
    final tahunText = _tahunController.text.trim();
    final tahun = int.tryParse(tahunText);
    if (_jenisIuran == _jenisSampah &&
        (tahun == null || tahun < 2000 || tahun > 2100)) {
      setState(() => _errorMessage = 'Masukkan tahun antara 2000 dan 2100.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      final data = <String, dynamic>{
        'jenis_iuran': _jenisIuran,
        'nominal_per_bulan': _jenisIuran == _jenisSampah
            ? nominalBulanan
            : null,
        'tahun': _jenisIuran == _jenisSampah ? tahun : null,
        'nama_iuran': _namaController.text.trim(),
        'deskripsi': _deskripsiController.text.trim().isEmpty
            ? null
            : _deskripsiController.text.trim(),
        'tujuan_iuran': _tujuanController.text.trim(),
        'total_iuran': _jenisIuran == _jenisSampah ? null : total,
        'total_terkumpul': _isEdit ? totalTerkumpul : null,
        'gang': _gang,
        'kegiatan_id':
            _jenisIuran == _jenisSampah ||
                _kegiatanId == null ||
                _kegiatanId == _pilihanCustom
            ? null
            : int.parse(_kegiatanId!),
        'kegiatan_custom_mode':
            _jenisIuran == 'custom' || _kegiatanId == _pilihanCustom,
        'kegiatan_custom':
            _jenisIuran == 'custom' || _kegiatanId == _pilihanCustom
            ? _kegiatanCustomController.text.trim()
            : null,
      };
      if (_isEdit) {
        final id = int.tryParse(widget.iuran?['id']?.toString() ?? '');
        if (id == null) throw Exception('ID iuran tidak valid.');
        await IuranService.ubahIuran(id, data);
      } else {
        await IuranService.tambahIuran(data);
      }

      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.toString().replaceFirst('Exception: ', '');
        _isSaving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Iuran' : 'Tambah Iuran')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null && _gangs.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_errorMessage!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _ambilOpsi,
                      child: const Text('Coba lagi'),
                    ),
                  ],
                ),
              ),
            )
          : _buildForm(),
    );
  }

  Widget _buildForm() {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_errorMessage != null) ...[
            Text(_errorMessage!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _namaController,
            maxLength: 150,
            decoration: const InputDecoration(
              labelText: 'Nama iuran',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Nama iuran wajib diisi.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _deskripsiController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Deskripsi (opsional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _jenisIuran,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Jenis iuran',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'kegiatan',
                child: Text('Iuran kegiatan'),
              ),
              DropdownMenuItem(value: 'custom', child: Text('Iuran custom')),
              DropdownMenuItem(
                value: _jenisSampah,
                child: Text('Iuran Sampah'),
              ),
            ],
            onChanged: (value) {
              if (value == null) return;
              setState(() {
                _jenisIuran = value;
                if (value == _jenisSampah) {
                  _kegiatanId = null;
                  if (_namaController.text.trim().isEmpty) {
                    _namaController.text = 'Iuran Sampah';
                  }
                  if (_tujuanController.text.trim().isEmpty) {
                    _tujuanController.text = 'Pengelolaan sampah lingkungan';
                  }
                } else if (value == 'custom') {
                  _kegiatanId = _pilihanCustom;
                }
              });
            },
          ),
          if (_jenisIuran == _jenisSampah) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _tahunController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Tahun kartu iuran',
                helperText:
                    'Status pembayaran dihitung untuk Januari–Desember.',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _nominalBulananController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Nominal iuran sampah per bulan (Rp)',
                helperText: 'Masukkan nominal bulanan yang berlaku.',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _tujuanController,
            maxLength: 255,
            decoration: const InputDecoration(
              labelText: 'Tujuan iuran',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Tujuan iuran wajib diisi.'
                : null,
          ),
          const SizedBox(height: 12),
          if (_jenisIuran != _jenisSampah)
            TextFormField(
              controller: _totalController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Target total iuran (Rp, opsional)',
                helperText: 'Kosongkan jika belum ditentukan.',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final totalText = value?.trim() ?? '';
                if (totalText.isEmpty) return null;

                final total = int.tryParse(totalText);
                if (total == null || total < 1) {
                  return 'Masukkan target total lebih dari nol.';
                }
                return null;
              },
            ),
          if (_isEdit && widget.iuran?['total_terkumpul'] != null) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _totalTerkumpulController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Aktual hasil iuran (Rp, opsional)',
                helperText: 'Masukkan jumlah dana yang sudah terkumpul.',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) {
                  return 'Aktual hasil iuran wajib diisi.';
                }

                final total = int.tryParse(text);
                if (total == null || total < 0) {
                  return 'Masukkan jumlah nol atau lebih.';
                }
                return null;
              },
            ),
          ],
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _gang,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Cakupan gang',
              border: OutlineInputBorder(),
            ),
            items: _gangs
                .map((gang) => DropdownMenuItem(value: gang, child: Text(gang)))
                .toList(),
            onChanged: (value) => setState(() => _gang = value),
            validator: (value) => value == null ? 'Pilih cakupan gang.' : null,
          ),
          const SizedBox(height: 16),
          if (_jenisIuran != _jenisSampah)
            DropdownButtonFormField<String>(
              initialValue: _kegiatanId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Kegiatan disetujui (opsional)',
                hintText: 'Pilih kegiatan atau Custom',
                border: OutlineInputBorder(),
              ),
              items: [
                const DropdownMenuItem<String>(
                  value: _pilihanCustom,
                  child: Text('Custom'),
                ),
                ..._kegiatan.map((item) {
                  final id = item['id']?.toString();
                  return DropdownMenuItem<String>(
                    value: id,
                    child: Text(item['nama_kegiatan']?.toString() ?? ''),
                  );
                }),
              ],
              onChanged: (value) => setState(() {
                _kegiatanId = value;
                _jenisIuran = value == _pilihanCustom ? 'custom' : 'kegiatan';
              }),
            ),
          if (_jenisIuran != _jenisSampah &&
              (_kegiatanId == _pilihanCustom || _jenisIuran == 'custom')) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _kegiatanCustomController,
              maxLength: 150,
              decoration: const InputDecoration(
                labelText: 'Nama kegiatan custom',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  _kegiatanId == _pilihanCustom &&
                      (value == null || value.trim().isEmpty)
                  ? 'Nama kegiatan wajib diisi.'
                  : null,
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _isSaving ? null : _simpan,
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan Iuran'),
          ),
        ],
      ),
    );
  }
}
