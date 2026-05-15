import 'text_cleaner.dart';

/// One OCR line (from ML Kit [TextLine] or synthetic from plain text).
class PassbookOcrLine {
  const PassbookOcrLine(this.text);
  final String text;
}

/// One OCR block (from ML Kit [TextBlock] or synthetic).
class PassbookOcrBlock {
  const PassbookOcrBlock(this.lines);
  final List<PassbookOcrLine> lines;
}

/// Full document: blocks + joined text for parsers that still scan blobs (IFSC).
class PassbookOcrDocument {
  PassbookOcrDocument({required this.blocks, required this.fullText});

  final List<PassbookOcrBlock> blocks;
  final String fullText;

  /// When only `recognizedText.text` is available: one line per synthetic block.
  factory PassbookOcrDocument.fromPlainText(String raw) {
    final cleaned = TextCleaner.cleanText(raw);
    final blocks = cleaned
        .split('\n')
        .map(TextCleaner.cleanLine)
        .where((l) => l.isNotEmpty)
        .map((l) => PassbookOcrBlock([PassbookOcrLine(l)]))
        .toList();
    return PassbookOcrDocument(blocks: blocks, fullText: cleaned);
  }

  /// Reading order: block order, then line order inside each block.
  List<String> flattenedLines() {
    final out = <String>[];
    for (final b in blocks) {
      for (final line in b.lines) {
        final t = line.text.trim();
        if (t.isNotEmpty) out.add(t);
      }
    }
    return out;
  }
}
