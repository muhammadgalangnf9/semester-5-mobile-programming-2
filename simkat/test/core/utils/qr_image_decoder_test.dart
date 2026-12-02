import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:qr/qr.dart';
import 'package:simkat/core/utils/qr_image_decoder.dart';

void main() {
  test('decodes a ronda QR token from PNG bytes', () {
    const token = 'signed-ronda-token.payload.signature';
    const scale = 6;
    const quietZone = 4;
    final qr = QrImage(
      QrCode.fromData(data: token, errorCorrectLevel: QrErrorCorrectLevel.L),
    );
    final side = (qr.moduleCount + quietZone * 2) * scale;
    final canvas = image.Image(width: side, height: side);
    image.fill(canvas, color: image.ColorRgb8(255, 255, 255));

    for (var row = 0; row < qr.moduleCount; row++) {
      for (var column = 0; column < qr.moduleCount; column++) {
        if (!qr.isDark(row, column)) continue;
        final left = (column + quietZone) * scale;
        final top = (row + quietZone) * scale;
        image.fillRect(
          canvas,
          x1: left,
          y1: top,
          x2: left + scale - 1,
          y2: top + scale - 1,
          color: image.ColorRgb8(0, 0, 0),
        );
      }
    }

    expect(decodeRondaQrImage(image.encodePng(canvas)), token);
  });
}
