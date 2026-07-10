import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Feature 5 - AI Meter Reading (assistive).
///
/// Runs on-device OCR over a meter photo and returns the number-like tokens it
/// found, cleaned of spaces and stray symbols. The UI shows these as tappable
/// options; the user picks the correct one. Nothing is auto-committed.
///
/// Honest note: seven-segment LCD meter displays are hard for general OCR. To
/// improve the odds we also OCR a contrast-enhanced, grayscale, upscaled copy
/// and merge the results. Even so, some digital meters may not be read - the
/// user can always type the value.
class OcrService {
  OcrService._();

  static Future<List<String>> readNumbers(String imagePath) async {
    final found = <String>{};
    await _ocrInto(imagePath, found);
    try {
      final processed = await _preprocess(imagePath);
      if (processed != null) {
        await _ocrInto(processed, found);
        try {
          await File(processed).delete();
        } catch (_) {}
      }
    } catch (_) {
      // Preprocessing is best-effort; ignore failures.
    }

    final list = found.toList()
      ..sort((a, b) {
        final byLen = b.replaceAll('.', '').length
            .compareTo(a.replaceAll('.', '').length);
        if (byLen != 0) return byLen;
        return (double.tryParse(b) ?? 0).compareTo(double.tryParse(a) ?? 0);
      });
    return list;
  }

  static Future<void> _ocrInto(String path, Set<String> out) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result =
          await recognizer.processImage(InputImage.fromFilePath(path));
      for (final block in result.blocks) {
        for (final line in block.lines) {
          _extractFromText(line.text, out);
          for (final element in line.elements) {
            _extractFromText(element.text, out);
          }
        }
      }
    } catch (_) {
      // ignore
    } finally {
      await recognizer.close();
    }
  }

  /// Produces a grayscale, contrast-boosted, upscaled copy to help OCR.
  static Future<String?> _preprocess(String path) async {
    final bytes = await File(path).readAsBytes();
    var image = img.decodeImage(bytes);
    if (image == null) return null;

    if (image.width < 1000) {
      image = img.copyResize(image, width: 1200);
    }
    image = img.grayscale(image);
    image = img.adjustColor(image, contrast: 1.6);
    image = img.contrast(image, contrast: 130);

    final dir = await getTemporaryDirectory();
    final outPath =
        '${dir.path}/ocr_${DateTime.now().millisecondsSinceEpoch}.png';
    await File(outPath).writeAsBytes(img.encodePng(image));
    return outPath;
  }

  static void _extractFromText(String text, Set<String> out) {
    final normalized = text
        .replaceAll(',', '')
        .replaceAll(RegExp(r'(?<=\d)\s+(?=\d)'), '');
    final matches = RegExp(r'\d+(?:\.\d+)?').allMatches(normalized);
    for (final m in matches) {
      var token = m.group(0)!;
      if (token.endsWith('.')) token = token.substring(0, token.length - 1);
      if (token.isNotEmpty) out.add(token);
    }
  }
}
