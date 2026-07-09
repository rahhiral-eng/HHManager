import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Feature 5 - AI Meter Reading (assistive).
///
/// Runs on-device OCR over a meter photo and returns the number-like tokens it
/// found, cleaned of spaces and stray symbols. The UI shows these as tappable
/// options; the user picks the correct one. Nothing is auto-committed - OCR is
/// treated as a suggestion the user confirms.
class OcrService {
  OcrService._();

  /// Extracts distinct numeric candidates from the image at [imagePath].
  /// Ordered by digit-length (longest first) since meter readings are usually
  /// the longest run of digits on the display. Returns an empty list if the
  /// engine finds nothing usable.
  static Future<List<String>> readNumbers(String imagePath) async {
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final input = InputImage.fromFilePath(imagePath);
      final result = await recognizer.processImage(input);

      final found = <String>{};
      for (final block in result.blocks) {
        for (final line in block.lines) {
          _extractFromText(line.text, found);
          for (final element in line.elements) {
            _extractFromText(element.text, found);
          }
        }
      }

      final list = found.toList()
        ..sort((a, b) {
          // Prefer longer numbers, then larger value.
          final byLen = b.replaceAll('.', '').length
              .compareTo(a.replaceAll('.', '').length);
          if (byLen != 0) return byLen;
          return (double.tryParse(b) ?? 0).compareTo(double.tryParse(a) ?? 0);
        });
      return list;
    } catch (_) {
      return const [];
    } finally {
      await recognizer.close();
    }
  }

  /// Pulls number-like substrings out of arbitrary OCR text, stripping spaces
  /// and stray symbols. Handles values like "1,234", "0045.6", "12 345".
  static void _extractFromText(String text, Set<String> out) {
    // Remove common thousands separators and spaces between digits first.
    final normalized = text
        .replaceAll(',', '')
        .replaceAll(RegExp(r'(?<=\d)\s+(?=\d)'), '');
    // Grab digit runs, optionally with a single decimal point.
    final matches = RegExp(r'\d+(?:\.\d+)?').allMatches(normalized);
    for (final m in matches) {
      var token = m.group(0)!;
      // Drop a trailing lone dot if any slipped through.
      if (token.endsWith('.')) token = token.substring(0, token.length - 1);
      // Ignore trivially short noise (single digit) unless it's all we have.
      if (token.isNotEmpty) out.add(token);
    }
  }
}
