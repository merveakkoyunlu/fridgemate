import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class ProfilePhotoProcessor {
  const ProfilePhotoProcessor();

  static const int maxFileSize = 50 * 1024;

  static const int maxDimension = 512;

  static const int minDimension = 128;

  // Fotoğrafı arka planda işler.
  Future<Uint8List> process(Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const FormatException('Fotoğraf dosyası boş.');
    }

    return Isolate.run(() => _compress(bytes));
  }

  static Uint8List _compress(Uint8List bytes) {
    final decoded = img.decodeImage(bytes, frame: 0);

    if (decoded == null) {
      throw const FormatException('Fotoğraf okunamadı.');
    }

    final original = img.bakeOrientation(decoded);

    final longestSide = math.max(original.width, original.height);

    var dimension = math.min(longestSide, maxDimension);

    while (true) {
      final scale = dimension / longestSide;

      final width = math.max(1, (original.width * scale).round());

      final height = math.max(1, (original.height * scale).round());

      final resized = img.copyResize(
        original,
        width: width,
        height: height,
        interpolation: img.Interpolation.average,
      );

      // Şeffaf alanları beyaz arka planla birleştir.
      final cleanImage = img.Image(
        width: width,
        height: height,
        numChannels: 3,
      );

      img.fill(cleanImage, color: img.ColorRgb8(255, 255, 255));

      img.compositeImage(cleanImage, resized);

      // Hedef boyuta ulaşana kadar kaliteyi azalt.
      for (final quality in [90, 85, 80, 75, 70, 60, 50]) {
        final compressed = img.encodeJpg(
          cleanImage,
          quality: quality,
          chroma: img.JpegChroma.yuv420,
        );

        if (compressed.lengthInBytes <= maxFileSize) {
          return compressed;
        }
      }

      if (dimension <= minDimension) {
        break;
      }

      dimension = math.max(minDimension, (dimension * 0.8).floor());
    }

    throw StateError('Fotoğraf izin verilen boyuta küçültülemedi.');
  }
}
