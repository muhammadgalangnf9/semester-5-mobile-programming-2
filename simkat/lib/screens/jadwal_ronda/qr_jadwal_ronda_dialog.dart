import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/services/api_service.dart';
import '../../core/services/jadwal_ronda_service.dart';

class QrJadwalRondaDialog extends StatefulWidget {
  final int jadwalId;

  const QrJadwalRondaDialog({super.key, required this.jadwalId});

  @override
  State<QrJadwalRondaDialog> createState() => _QrJadwalRondaDialogState();
}

class _QrJadwalRondaDialogState extends State<QrJadwalRondaDialog> {
  Timer? _timer;
  String? _token;
  String? _errorMessage;
  bool _isLoading = true;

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

  @override
  void initState() {
    super.initState();
    _ambilToken();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _ambilToken() async {
    if (_token == null && mounted) {
      setState(() => _isLoading = true);
    }

    final requestStartedAt = DateTime.now();
    try {
      final response = await JadwalRondaService.getTokenQr(widget.jadwalId);
      final data = response['data'];
      final token = data is Map ? data['token']?.toString() : null;
      final expiresAt = data is Map
          ? int.tryParse(data['berlaku_sampai']?.toString() ?? '')
          : null;
      final serverTime = data is Map
          ? int.tryParse(data['server_time']?.toString() ?? '')
          : null;
      if (token == null ||
          token.isEmpty ||
          expiresAt == null ||
          serverTime == null) {
        throw Exception('Token QR tidak ditemukan.');
      }
      if (!mounted) return;
      setState(() {
        _token = token;
        _errorMessage = null;
        _isLoading = false;
      });
      _timer?.cancel();
      final elapsedSeconds = DateTime.now()
          .difference(requestStartedAt)
          .inSeconds;
      final secondsUntilExpiry = expiresAt - serverTime - elapsedSeconds;
      _timer = Timer(
        Duration(seconds: secondsUntilExpiry > 1 ? secondsUntilExpiry - 1 : 1),
        _ambilToken,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _token = null;
        _errorMessage = _pesanError(error);
        _isLoading = false;
      });
      _timer?.cancel();
      if (error is! ApiException || error.statusCode != 422) {
        _timer = Timer(const Duration(seconds: 10), _ambilToken);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('QR Dinamis Jadwal Ronda'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.all(32),
                child: CircularProgressIndicator(),
              )
            else if (_token != null)
              QrImageView(
                data: _token!,
                version: QrVersions.auto,
                size: 260,
                gapless: false,
              ),
            if (_errorMessage != null) ...[
              const Icon(Icons.info_outline, color: Colors.orange, size: 32),
              const SizedBox(height: 8),
              Text(_errorMessage!, textAlign: TextAlign.center),
              TextButton(
                onPressed: _ambilToken,
                child: const Text('Coba lagi'),
              ),
            ],
            const SizedBox(height: 8),
            const Text(
              'Kode diperbarui setiap 60 detik dan hanya berlaku saat jadwal ronda berlangsung.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
      ],
    );
  }
}
