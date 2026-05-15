import 'package:credit_card_check/domain/parsers/passbook_ocr_layout.dart';
import 'package:credit_card_check/domain/parsers/text_cleaner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Maps ML Kit [RecognizedText] → domain-neutral [PassbookOcrDocument] (no parsing logic).
PassbookOcrDocument passbookDocumentFromRecognizedText(RecognizedText recognized) {
  final blocks = <PassbookOcrBlock>[];
  for (final block in recognized.blocks) {
    final lines = <PassbookOcrLine>[];
    for (final line in block.lines) {
      final t = TextCleaner.cleanLine(line.text);
      if (t.isNotEmpty) lines.add(PassbookOcrLine(t));
    }
    if (lines.isNotEmpty) blocks.add(PassbookOcrBlock(lines));
  }
  final full = TextCleaner.cleanText(recognized.text);
  return PassbookOcrDocument(blocks: blocks, fullText: full);
}
