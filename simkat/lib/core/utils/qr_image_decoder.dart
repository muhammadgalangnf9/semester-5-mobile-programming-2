import 'dart:typed_data';

import 'package:image/image.dart' as image;
import 'package:zxing2/qrcode.dart';

String? decodeRondaQrImage(Uint8List bytes) {
  final decodedImage = image.decodeImage(bytes);
  if (decodedImage == null) return null;

  final pixels = decodedImage
      .convert(numChannels: 4)
      .getBytes(order: image.ChannelOrder.rgba);
  final source = RGBLuminanceSource(
    decodedImage.width,
    decodedImage.height,
    pixels.buffer.asInt32List(
      pixels.offsetInBytes,
      pixels.lengthInBytes ~/ Int32List.bytesPerElement,
    ),
  );

  try {
    final bitmap = BinaryBitmap(HybridBinarizer(source));
    return QRCodeReader().decode(bitmap).text;
  } on ReaderException {
    return null;
  }
}
