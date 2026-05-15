import 'dart:io';

import 'package:credit_card_check/domain/parsers/passbook_ocr_layout.dart';
import 'package:get/get.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'passbook_mlkit_adapter.dart';
import 'scan_debug_log.dart';

/// On-device OCR only — no parsing here (PRD §7). One recognizer per call so we
/// always close native resources (singleton recognizers are easy to leak).
class OcrService extends GetxService {
  /// Reads all text from a JPEG/PNG on disk.
  Future<String> extractTextFromFile(
    File imageFile, {
    bool debugCard = false,
    bool debugPassbook = false,
  }) async {
    if (debugCard) {
      logCardScan('OCR.start', 'file=${imageFile.path} exists=${imageFile.existsSync()}');
    }
    if (debugPassbook) {
      logPassbookScan('OCR.start', 'file=${imageFile.path} exists=${imageFile.existsSync()}');
    }
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final input = InputImage.fromFile(imageFile);
      final recognized = await recognizer.processImage(input);
      final text = recognized.text;
      if (debugCard) {
        logCardScan('OCR.done', 'chars=${text.length} blocks=${recognized.blocks.length}');
        for (var i = 0; i < recognized.blocks.length; i++) {
          final b = recognized.blocks[i];
          logCardScan('OCR.block[$i]', '${b.text.replaceAll('\n', ' ↳ ')} (lines=${b.lines.length})');
        }
        logCardScanLong('OCR.fullText', text);
      }
      if (debugPassbook) {
        logPassbookScan('OCR.done', 'chars=${text.length} blocks=${recognized.blocks.length}');
        for (var i = 0; i < recognized.blocks.length; i++) {
          final b = recognized.blocks[i];
          logPassbookScan('OCR.block[$i]', '${b.text.replaceAll('\n', ' ↳ ')} (lines=${b.lines.length})');
        }
        logPassbookScanLong('OCR.fullText', text);
      }
      return text;
    } catch (e, st) {
      if (debugCard) {
        logCardScan('OCR.error', '$e');
        logCardScan('OCR.stack', st);
      }
      if (debugPassbook) {
        logPassbookScan('OCR.error', '$e');
        logPassbookScan('OCR.stack', st);
      }
      rethrow;
    } finally {
      await recognizer.close();
    }
  }

  /// Convenience when only a path is available.
  Future<String> extractTextFromPath(
    String absolutePath, {
    bool debugCard = false,
    bool debugPassbook = false,
  }) {
    return extractTextFromFile(
      File(absolutePath),
      debugCard: debugCard,
      debugPassbook: debugPassbook,
    );
  }

  /// Block/line layout for passbook parsing (same OCR path as [extractTextFromFile]).
  Future<PassbookOcrDocument> extractPassbookDocumentFromFile(
    File imageFile, {
    bool debugPassbook = false,
  }) async {
    if (debugPassbook) {
      logPassbookScan('OCR.start', 'file=${imageFile.path} exists=${imageFile.existsSync()}');
    }
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final input = InputImage.fromFile(imageFile);
      final recognized = await recognizer.processImage(input);
      if (debugPassbook) {
        final text = recognized.text;
        logPassbookScan('OCR.done', 'chars=${text.length} blocks=${recognized.blocks.length}');
        for (var i = 0; i < recognized.blocks.length; i++) {
          final b = recognized.blocks[i];
          logPassbookScan('OCR.block[$i]', '${b.text.replaceAll('\n', ' ↳ ')} (lines=${b.lines.length})');
        }
        logPassbookScanLong('OCR.fullText', text);
      }
      return passbookDocumentFromRecognizedText(recognized);
    } catch (e, st) {
      if (debugPassbook) {
        logPassbookScan('OCR.error', '$e');
        logPassbookScan('OCR.stack', st);
      }
      rethrow;
    } finally {
      await recognizer.close();
    }
  }

  Future<PassbookOcrDocument> extractPassbookDocumentFromPath(
    String absolutePath, {
    bool debugPassbook = false,
  }) {
    return extractPassbookDocumentFromFile(
      File(absolutePath),
      debugPassbook: debugPassbook,
    );
  }
}
