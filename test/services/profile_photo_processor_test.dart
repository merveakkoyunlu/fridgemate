import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'package:fridgemate/services/profile_photo_processor.dart';

void main() {
  const processor = ProfilePhotoProcessor();

  group('ProfilePhotoProcessor testleri', () {
    test('Boş fotoğraf dosyası reddedilir', () async {
      await expectLater(
        processor.process(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
    });

    test('Geçersiz fotoğraf dosyası reddedilir', () async {
      final invalidBytes = Uint8List(512);

      await expectLater(
        processor.process(invalidBytes),
        throwsA(isA<FormatException>()),
      );
    });

    test('PNG fotoğraf JPEG formatına dönüştürülür', () async {
      final image = img.Image(width: 300, height: 300);

      img.fill(image, color: img.ColorRgb8(120, 60, 200));

      final result = await processor.process(img.encodePng(image));

      expect(result, isNotEmpty);
      expect(result[0], 0xFF);
      expect(result[1], 0xD8);
      expect(img.decodeJpg(result), isNotNull);
    });

    test('JPEG fotoğraf başarıyla işlenir', () async {
      final image = img.Image(width: 400, height: 400);

      img.fill(image, color: img.ColorRgb8(80, 150, 220));

      final result = await processor.process(img.encodeJpg(image));

      expect(result, isNotEmpty);
      expect(img.decodeJpg(result), isNotNull);

      expect(result.lengthInBytes, lessThanOrEqualTo(50 * 1024));
    });

    test('Yatay fotoğrafın en-boy oranı korunur', () async {
      final image = img.Image(width: 1024, height: 512);

      final result = await processor.process(img.encodePng(image));

      final decoded = img.decodeJpg(result)!;

      expect(decoded.width, 512);
      expect(decoded.height, 256);
    });

    test('Dikey fotoğrafın en-boy oranı korunur', () async {
      final image = img.Image(width: 512, height: 1024);

      final result = await processor.process(img.encodePng(image));

      final decoded = img.decodeJpg(result)!;

      expect(decoded.width, 256);
      expect(decoded.height, 512);
    });

    test('Kare fotoğraf doğru boyutlandırılır', () async {
      final image = img.Image(width: 1000, height: 1000);

      final result = await processor.process(img.encodePng(image));

      final decoded = img.decodeJpg(result)!;

      expect(decoded.width, 512);
      expect(decoded.height, 512);
    });

    test('Küçük fotoğraflar gereksiz büyütülmez', () async {
      final image = img.Image(width: 100, height: 80);

      final result = await processor.process(img.encodePng(image));

      final decoded = img.decodeJpg(result)!;

      expect(decoded.width, 100);
      expect(decoded.height, 80);
    });

    test('Şeffaf PNG arka planı beyaza dönüştürülür', () async {
      final image = img.Image(width: 200, height: 200, numChannels: 4);

      img.fill(image, color: img.ColorRgba8(0, 0, 0, 0));

      final result = await processor.process(img.encodePng(image));

      final decoded = img.decodeJpg(result)!;
      final pixel = decoded.getPixel(100, 100);

      expect(pixel.r, greaterThanOrEqualTo(245));
      expect(pixel.g, greaterThanOrEqualTo(245));
      expect(pixel.b, greaterThanOrEqualTo(245));
    });

    test('Karmaşık fotoğraf 50 KiB sınırını aşmaz', () async {
      final random = Random(42);

      final image = img.Image(width: 800, height: 800);

      for (final pixel in image) {
        pixel
          ..r = random.nextInt(256)
          ..g = random.nextInt(256)
          ..b = random.nextInt(256);
      }

      final original = img.encodePng(image);

      final result = await processor.process(original);

      final decoded = img.decodeJpg(result)!;

      expect(result, isNotEmpty);

      expect(result.lengthInBytes, lessThanOrEqualTo(50 * 1024));

      expect(result.lengthInBytes, lessThan(original.lengthInBytes));

      expect(decoded.width, lessThanOrEqualTo(512));
      expect(decoded.height, lessThanOrEqualTo(512));
      expect(decoded.width, decoded.height);
    });
  });
}
