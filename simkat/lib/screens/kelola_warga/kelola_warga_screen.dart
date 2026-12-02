import 'package:flutter/material.dart';

import '../../core/services/kelola_warga_service.dart';
import '../../layouts/main_layout.dart';
import 'tambah_warga_screen.dart';
import 'edit_warga_screen.dart';
import 'detail_warga_screen.dart';

class KelolaWargaScreen extends StatefulWidget {
  final Map<String, dynamic> pengguna;

  const KelolaWargaScreen({super.key, required this.pengguna});

  @override
  State<KelolaWargaScreen> createState() => _KelolaWargaScreenState();
}

class _KelolaWargaScreenState extends State<KelolaWargaScreen> {
  final TextEditingController _searchController = TextEditingController();

  List<dynamic> _daftarWarga = [];
  List<String> _daftarBlok = [];
  Map<String, dynamic>? _ketuaRT;
  final Set<int> _statusSedangDiubah = {};

  bool _isLoading = true;
  String? _errorMessage;

  String? _filterGang;
  String? _filterBlok;
  String? _filterStatus;
  String? _filterRole;

  int _currentPage = 1;
  int _lastPage = 1;
  int _totalWarga = 0;

  static const List<String> _daftarGang = [
    'Gang E6',
    'Gang E4/E5',
    'Gang E2/E3',
    'Gang C16/E1',
  ];

  @override
  void initState() {
    super.initState();
    _ambilDataWarga();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _ambilDataWarga({int page = 1}) async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await KelolaWargaService.getWarga(
        search: _searchController.text.trim(),
        gang: _filterGang,
        blok: _filterBlok,
        status: _filterStatus,
        role: _filterRole,
        page: page,
      );

      if (!mounted) return;

      final data = response['data'] as List<dynamic>? ?? [];
      final meta = response['meta'] as Map<String, dynamic>? ?? {};
      final ketuaRTData = response['ketua_rt'];

      final daftarBlok = (response['daftar_blok'] as List<dynamic>? ?? [])
          .map((blok) => blok.toString())
          .toList();

      setState(() {
        _daftarWarga = data;
        _daftarBlok = daftarBlok;

        _ketuaRT = ketuaRTData is Map
            ? Map<String, dynamic>.from(ketuaRTData)
            : null;

        _currentPage = meta['current_page'] ?? 1;
        _lastPage = meta['last_page'] ?? 1;
        _totalWarga = meta['total'] ?? data.length;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _bukaTambahWarga() async {
    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const TambahWargaScreen()),
    );

    if (berhasil == true && mounted) {
      await _ambilDataWarga();
    }
  }

  Future<void> _bukaDetailWarga(int wargaId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailWargaScreen(wargaId: wargaId)),
    );
  }

  Future<void> _bukaEditWarga(int wargaId) async {
    final berhasil = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EditWargaScreen(wargaId: wargaId)),
    );

    if (berhasil == true && mounted) {
      await _ambilDataWarga(page: _currentPage);
    }
  }

  Future<void> _ubahStatusWarga(Map<String, dynamic> warga) async {
    final id = int.tryParse(warga['id'].toString());

    if (id == null) return;

    final statusAktif = warga['status']?.toString() == 'aktif';
    final nama = warga['nama']?.toString() ?? 'warga ini';

    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          statusAktif ? 'Nonaktifkan warga?' : 'Aktifkan warga?',
          style: const TextStyle(fontSize: 17),
        ),
        content: Text(
          'Yakin ingin ${statusAktif ? 'menonaktifkan' : 'mengaktifkan'} akun $nama?',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(statusAktif ? 'Nonaktifkan' : 'Aktifkan'),
          ),
        ],
      ),
    );

    if (konfirmasi != true || !mounted) return;

    setState(() {
      _statusSedangDiubah.add(id);
    });

    try {
      final response = await KelolaWargaService.ubahStatusWarga(id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            response['pesan']?.toString() ?? 'Status warga berhasil diubah.',
          ),
          backgroundColor: Colors.green,
        ),
      );

      await _ambilDataWarga(page: _currentPage);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _statusSedangDiubah.remove(id);
        });
      }
    }
  }

  void _resetFilter() {
    _searchController.clear();

    setState(() {
      _filterGang = null;
      _filterBlok = null;
      _filterStatus = null;
      _filterRole = null;
    });

    _ambilDataWarga();
  }

  String _formatRole(Map<String, dynamic> warga) {
    final role = warga['role'];

    if (role is Map) {
      return role['nama_role']?.toString() ?? 'Warga';
    }

    return 'Warga';
  }

  String _formatGang(dynamic gang) {
    return gang?.toString() ?? '-';
  }

  Color _warnaStatus(String status) {
    return status == 'aktif' ? Colors.green.shade700 : Colors.red.shade700;
  }

  @override
  Widget build(BuildContext context) {
    return MainLayout(
      title: 'Kelola Warga',
      selectedMenu: 'Kelola Warga',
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
                const SizedBox(height: 12),
                _buildFilter(isDesktop),
                const SizedBox(height: 12),
                Expanded(child: _buildDaftarWarga()),
                if (!_isLoading && _errorMessage == null) _buildPagination(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(bool isDesktop) {
    final judul = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Daftar Warga',
          style: TextStyle(
            fontSize: isDesktop ? 19 : 17,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF1E293B),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Kelola data akun warga lingkungan RT.',
          style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
        ),
      ],
    );

    final tombolTambah = ElevatedButton.icon(
      onPressed: _bukaTambahWarga,
      icon: const Icon(Icons.person_add_alt_1, size: 16),
      label: const Text('Tambah Warga', style: TextStyle(fontSize: 12)),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.blue.shade700,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        minimumSize: const Size(0, 38),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          judul,
          const Spacer(),
          tombolTambah,
        ],
      );
    }

    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        judul,
        tombolTambah,
      ],
    );
  }

  Widget _buildInfoTotal() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: Colors.blue.shade100),
      ),
      child: Row(
        children: [
          Icon(Icons.people_outline, color: Colors.blue.shade700, size: 21),
          const SizedBox(width: 7),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  color: Colors.blue.shade800,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
                children: [
                  const TextSpan(text: 'Total Warga: '),
                  TextSpan(
                    text: '$_totalWarga',
                    style: TextStyle(
                      color: Colors.blue.shade900,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilter(bool isDesktop) {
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
            controller: _searchController,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _ambilDataWarga(),
            style: const TextStyle(fontSize: 12),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Cari nama atau username...',
              hintStyle: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              prefixIcon: const Icon(Icons.search, size: 19),
              suffixIcon: IconButton(
                tooltip: 'Cari',
                icon: const Icon(Icons.arrow_forward, size: 18),
                onPressed: () => _ambilDataWarga(),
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
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _buildDropdown(
                  label: 'Gang',
                  value: _filterGang,
                  values: _daftarGang,
                  onChanged: (value) {
                    setState(() {
                      _filterGang = value;
                      _filterBlok = null;
                    });
                    _ambilDataWarga();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDropdown(
                  label: 'Status',
                  value: _filterStatus,
                  values: const ['aktif', 'nonaktif'],
                  labels: const ['Aktif', 'Nonaktif'],
                  onChanged: (value) {
                    setState(() {
                      _filterStatus = value;
                    });
                    _ambilDataWarga();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _buildDropdown(
                  label: 'Blok',
                  value: _filterBlok,
                  values: _daftarBlok,
                  enabled: _daftarBlok.isNotEmpty,
                  onChanged: (value) {
                    setState(() {
                      _filterBlok = value;
                    });
                    _ambilDataWarga();
                  },
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildDropdown(
                  label: 'Role',
                  value: _filterRole,
                  values: const [
                    'ketua_rt',
                    'warga_pj_kegiatan_dan_jadwal_ronda',
                    'warga_biasa',
                    'warga_pj_iuran_dan_denda_ronda',
                  ],
                  labels: const [
                    'Ketua RT',
                    'Warga PJ Kegiatan dan Jadwal Ronda',
                    'Warga Biasa',
                    'Warga PJ Iuran dan Denda Ronda',
                  ],
                  onChanged: (value) {
                    setState(() {
                      _filterRole = value;
                    });
                    _ambilDataWarga();
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: _buildInfoTotal()),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: _resetFilter,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text(
                  'Reset Filter',
                  style: TextStyle(fontSize: 11),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.grey.shade700,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  minimumSize: const Size(0, 34),
                  visualDensity: VisualDensity.compact,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required String label,
    required String? value,
    required List<String> values,
    required ValueChanged<String?> onChanged,
    List<String>? labels,
    bool enabled = true,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        isDense: true,
        labelText: label,
        labelStyle: const TextStyle(fontSize: 11),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(7)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
      ),
      style: const TextStyle(fontSize: 11, color: Colors.black87),
      items: [
        const DropdownMenuItem<String>(value: null, child: Text('Semua')),
        ...List.generate(values.length, (index) {
          return DropdownMenuItem<String>(
            value: values[index],
            child: Text(
              labels != null ? labels[index] : values[index],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }),
      ],
      onChanged: enabled ? onChanged : null,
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
                  _ambilDataWarga(page: _currentPage - 1);
                },
              ),
              const SizedBox(width: 4),
              _buildPageButton(
                icon: Icons.chevron_right,
                enabled: _currentPage < _lastPage,
                onPressed: () {
                  _ambilDataWarga(page: _currentPage + 1);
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

  Widget _buildDaftarWarga() {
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
                _ambilDataWarga(page: _currentPage);
              },
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Coba Lagi', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      );
    }

    if (_daftarWarga.isEmpty && _ketuaRT == null) {
      return RefreshIndicator(
        onRefresh: () {
          return _ambilDataWarga(page: _currentPage);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 75),
            Icon(Icons.people_outline, size: 42, color: Colors.grey),
            SizedBox(height: 10),
            Center(
              child: Text(
                'Data warga tidak ditemukan.',
                style: TextStyle(color: Colors.grey, fontSize: 12),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () {
        return _ambilDataWarga(page: _currentPage);
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 4),
        itemCount: _daftarWarga.length + (_ketuaRT == null ? 0 : 1),
        separatorBuilder: (_, _) => const SizedBox(height: 7),
        itemBuilder: (context, index) {
          if (_ketuaRT != null && index == 0) {
            return _buildKartuWarga(_ketuaRT!, isKetuaRT: true);
          }

          final wargaIndex = index - (_ketuaRT == null ? 0 : 1);

          return _buildKartuWarga(
            Map<String, dynamic>.from(_daftarWarga[wargaIndex]),
          );
        },
      ),
    );
  }

  Widget _buildKartuWarga(
    Map<String, dynamic> warga, {
    bool isKetuaRT = false,
  }) {
    final id = int.tryParse(warga['id'].toString());
    final nama = warga['nama']?.toString() ?? '-';
    final username = warga['username']?.toString() ?? '-';
    final status = warga['status']?.toString() ?? 'nonaktif';
    final colorStatus = _warnaStatus(status);
    final gang = _formatGang(warga['gang']);
    final blok = warga['blok']?.toString() ?? '-';
    final role = _formatRole(warga);

    final isChangingStatus = id != null && _statusSedangDiubah.contains(id);

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(9),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: Colors.blue.shade50,
                  child: Text(
                    nama.isNotEmpty ? nama[0].toUpperCase() : '?',
                    style: TextStyle(
                      color: Colors.blue.shade800,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Username: $username',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '$role • $gang • Blok $blok',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade500,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colorStatus.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: colorStatus,
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionButton(
                  tooltip: 'Detail Warga',
                  icon: Icons.visibility_outlined,
                  color: Colors.blue.shade700,
                  onPressed: id == null ? null : () => _bukaDetailWarga(id),
                ),
                const SizedBox(width: 5),
                _buildActionButton(
                  tooltip: 'Edit Warga',
                  icon: Icons.edit_outlined,
                  color: Colors.green.shade700,
                  onPressed: id == null ? null : () => _bukaEditWarga(id),
                ),
                if (!isKetuaRT) ...[
                  const SizedBox(width: 5),
                  TextButton.icon(
                    onPressed: id == null || isChangingStatus
                        ? null
                        : () => _ubahStatusWarga(warga),
                    icon: isChangingStatus
                        ? const SizedBox(
                            width: 13,
                            height: 13,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(
                            status == 'aktif'
                                ? Icons.person_off_outlined
                                : Icons.person_outline,
                            size: 15,
                          ),
                    label: Text(
                      status == 'aktif' ? 'Nonaktifkan' : 'Aktifkan',
                      style: const TextStyle(fontSize: 10),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: status == 'aktif'
                          ? Colors.red.shade700
                          : Colors.green.shade700,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 5,
                      ),
                      minimumSize: const Size(0, 32),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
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
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      padding: EdgeInsets.zero,
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: color),
    );
  }
}
