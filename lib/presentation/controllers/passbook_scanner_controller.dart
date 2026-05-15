import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/utils/ocr_service.dart';
import '../../core/utils/scan_debug_log.dart';
import '../../data/models/bank_details.dart';
import '../../domain/parsers/passbook_parser.dart';

class PassbookScannerController extends GetxController {
  final ImagePicker _picker = ImagePicker();

  String? previewPath;
  BankDetails? details;
  String? flowError;
  bool busy = false;

  Future<void> runOcr(String path) async {
    busy = true;
    flowError = null;
    details = null;
    update();
    try {
      logPassbookScan('screen.runOcr.start', path);
      final doc = await Get.find<OcrService>().extractPassbookDocumentFromPath(path, debugPassbook: true);
      logPassbookScan('screen.runOcr.ocrDone', 'chars=${doc.fullText.length} blocks=${doc.blocks.length}');
      final parsed = parsePassbookDocument(doc);
      logPassbookScan('screen.runOcr.parsed', 'hasData=${parsed.hasData}');
      details = parsed;
      if (!parsed.hasData) {
        flowError = 'No bank fields detected. Include the printed header (name / account / IFSC).';
      } else {
        flowError = null;
      }
    } catch (e, st) {
      logPassbookScan('screen.runOcr.error', e);
      logPassbookScan('screen.runOcr.stack', st);
      flowError = 'OCR failed: $e';
    } finally {
      busy = false;
      update();
    }
  }

  Future<void> fromGallery() async {
    await Permission.photos.request();
    final x = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 92,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (x == null) return;
    previewPath = x.path;
    update();
    await runOcr(x.path);
  }

  Future<void> fromCamera() async {
    final c = await Permission.camera.request();
    if (!c.isGranted) {
      flowError = 'Camera permission denied.';
      update();
      return;
    }
    final x = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 92,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (x == null) return;
    previewPath = x.path;
    update();
    await runOcr(x.path);
  }

  void reset() {
    previewPath = null;
    details = null;
    flowError = null;
    update();
  }
}
