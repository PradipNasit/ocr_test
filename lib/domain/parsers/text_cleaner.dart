/// OCR cleanup for passbook parsing — **no** global S→5 on prose (names/labels).
abstract final class TextCleaner {
  /// Single ML Kit line: trim + collapse spaces.
  static String cleanLine(String line) {
    return line.replaceAll('\r', '').replaceAll(RegExp(r'[ \t]+'), ' ').trim();
  }

  /// Layout-only: newlines, trim lines, collapse horizontal whitespace. Preserves line order.
  static String cleanText(String input) {
    var t = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = t.split('\n').map((l) => l.replaceAll(RegExp(r'[ \t]+'), ' ').trim()).where((l) => l.isNotEmpty);
    return lines.join('\n');
  }

  /// Uppercase + strip non-alphanumerics (IFSC blob scan only).
  static String compactAlphaNumericUpper(String s) {
    return s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  }

  /// OCR fixes **only** for digit-heavy fragments (account tail, MICR line digits).
  static String applyDigitOcrFixes(String fragment) {
    return fragment.replaceAllMapped(RegExp(r'[OoIl|!Ss]'), (m) {
      switch (m.group(0)) {
        case 'O':
        case 'o':
          return '0';
        case 'l':
        case 'I':
        case '|':
        case '!':
        case 'i':
          return '1';
        case 'S':
        case 's':
          return '5';
        default:
          return m.group(0)!;
      }
    });
  }
}
