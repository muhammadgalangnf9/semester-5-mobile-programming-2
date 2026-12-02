import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/services/api_service.dart';
import '../../core/services/jadwal_ronda_service.dart';
import '../../core/utils/qr_image_decoder.dart';

class ScanRondaScreen extends StatefulWidget {
  const ScanRondaScreen({super.key});

  @override
  State<ScanRondaScreen> createState() => _ScanRondaScreenState();
}

class _ScanRondaScreenState extends State<ScanRondaScreen> {
  final MobileScannerController _scannerController = MobileScannerController();
  bool _isProcessing = false;
  String? _result;
  bool? _wasSuccessful;

  @override
  void dispose() {
    unawaited(_scannerController.dispose());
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

  Future<void> _prosesScan(String token) async {
    if (_isProcessing || _result != null) return;
    setState(() => _isProcessing = true);

    await _kirimToken(token);
  }

  Future<void> _kirimToken(String token) async {
    try {
      final response = await JadwalRondaService.scanQrRonda(token);
      if (!mounted) return;
      setState(() {
        _result =
            response['pesan']?.toString() ?? 'Kehadiran berhasil dicatat.';
        _wasSuccessful = true;
        _isProcessing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _result = _pesanError(error);
        _wasSuccessful = false;
        _isProcessing = false;
      });
    }
  }

  Future<void> _scanDariGambar() async {
    if (_isProcessing || _result != null) return;
    setState(() => _isProcessing = true);

    try {
      final gambar = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (gambar == null) {
        if (mounted) setState(() => _isProcessing = false);
        return;
      }

      final token = await compute(
        decodeRondaQrImage,
        await gambar.readAsBytes(),
      );
      if (token == null) {
        if (!mounted) return;
        setState(() {
          _result = 'Tidak ditemukan QR ronda pada gambar.';
          _wasSuccessful = false;
          _isProcessing = false;
        });
        return;
      }

      await _kirimToken(token);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _result = _pesanError(error);
        _wasSuccessful = false;
        _isProcessing = false;
      });
    }
  }

  void _scanLagi() {
    setState(() {
      _isProcessing = false;
      _result = null;
      _wasSuccessful = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Ronda'),
        actions: [
          IconButton(
            tooltip: 'Pilih gambar QR dari galeri',
            onPressed: _scanDariGambar,
            icon: const Icon(Icons.photo_library_outlined),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: (capture) {
              if (capture.barcodes.isEmpty) return;
              final token = capture.barcodes.first.rawValue;
              if (token != null && token.isNotEmpty) {
                _prosesScan(token);
              }
            },
          ),
          if (_result == null)
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                color: Colors.black54,
                padding: const EdgeInsets.all(20),
                child: Text(
                  _isProcessing
                      ? 'Memverifikasi QR...'
                      : 'Arahkan kamera ke QR jadwal ronda yang sedang aktif.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
                ),
              ),
            ),
          if (_result != null)
            Center(
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _wasSuccessful == true
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                        color: _wasSuccessful == true
                            ? Colors.green
                            : Colors.red,
                        size: 52,
                      ),
                      const SizedBox(height: 12),
                      Text(_result!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _scanLagi,
                        icon: const Icon(Icons.qr_code_scanner),
                        label: const Text('Scan lagi'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
