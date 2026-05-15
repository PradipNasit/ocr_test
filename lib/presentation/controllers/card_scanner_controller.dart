import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/utils/ocr_service.dart';
import '../../core/utils/scan_debug_log.dart';
import '../../data/models/card_details.dart';
import '../../domain/parsers/card_parser.dart';

class CardScannerController extends GetxController {
  final ImagePicker _picker = ImagePicker();

  CameraController? _camera;
  CameraController? get camera => _camera;

  String? initError;
  String? previewPath;
  CardDetails? details;
  String? flowError;
  bool busy = false;

  void _onCameraTick() => update();

  @override
  void onInit() {
    super.onInit();
    initCamera();
  }

  @override
  void onClose() {
    _camera?.removeListener(_onCameraTick);
    logCardScan('screen.dispose', 'disposing camera');
    _camera?.dispose();
    super.onClose();
  }

  Future<void> initCamera() async {
    logCardScan('screen._initCamera', 'requesting permission');
    final cam = await Permission.camera.request();
    logCardScan('screen._initCamera.permission', cam);
    if (!cam.isGranted) {
      initError = 'Camera permission is required for live preview.';
      logCardScan('screen._initCamera', 'denied → $initError');
      update();
      return;
    }
    try {
      final cams = await availableCameras();
      logCardScan('screen._initCamera.cameras', cams.length);
      if (cams.isEmpty) {
        initError = 'No camera hardware reported.';
        logCardScan('screen._initCamera', 'no cameras');
        update();
        return;
      }
      final back = cams.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cams.first,
      );
      logCardScan('screen._initCamera.usingLens', '${back.lensDirection} ${back.name}');
      final controller = CameraController(
        back,
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      logCardScan(
        'screen._initCamera.previewSize',
        '${controller.value.previewSize} aspect=${controller.value.aspectRatio}',
      );
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
      await controller.setFocusMode(FocusMode.auto);
      await controller.setFlashMode(FlashMode.off);
      controller.addListener(_onCameraTick);
      _camera = controller;
      initError = null;
      logCardScan('screen._initCamera', 'ready');
    } catch (e, st) {
      initError = 'Camera init failed: $e';
      logCardScan('screen._initCamera.error', e);
      logCardScan('screen._initCamera.stack', st);
    }
    update();
  }

  Future<void> runOcrOnFile(String path) async {
    logCardScan('screen._runOcrOnFile.start', path);
    busy = true;
    flowError = null;
    details = null;
    update();
    try {
      final raw = await Get.find<OcrService>().extractTextFromPath(path, debugCard: true);
      logCardScan('screen._runOcrOnFile.ocrReturned', 'len=${raw.length}');
      final parsed = parseCard(raw);
      logCardScan('screen._runOcrOnFile.parsed', 'hasData=${parsed.hasData} isValid=${parsed.isValid}');
      details = parsed;
      if (!parsed.hasData) {
        flowError = 'No card fields detected. Retake with sharper focus and less glare.';
      } else {
        flowError = null;
      }
      logCardScan('screen._runOcrOnFile.ui', 'flowError=$flowError');
    } catch (e, st) {
      logCardScan('screen._runOcrOnFile.catch', e);
      logCardScan('screen._runOcrOnFile.stack', st);
      flowError = 'OCR failed: $e';
    } finally {
      busy = false;
      logCardScan('screen._runOcrOnFile.finally', 'busy=false');
      update();
    }
  }

  Future<void> captureFromCamera() async {
    final cam = _camera;
    logCardScan(
      'screen._captureFromCamera',
      'camNull=${cam == null} init=${cam?.value.isInitialized} taking=${cam?.value.isTakingPicture}',
    );
    if (cam == null || !cam.value.isInitialized || cam.value.isTakingPicture) return;
    try {
      await cam.lockCaptureOrientation(DeviceOrientation.portraitUp);
      final shot = await cam.takePicture();
      logCardScan('screen._captureFromCamera.saved', shot.path);
      previewPath = shot.path;
      update();
      await runOcrOnFile(shot.path);
    } catch (e, st) {
      logCardScan('screen._captureFromCamera.error', e);
      logCardScan('screen._captureFromCamera.stack', st);
      flowError = 'Capture failed: $e';
      update();
    }
  }

  Future<void> pickGallery() async {
    logCardScan('screen._pickGallery', 'opening picker');
    await Permission.photos.request();
    final x = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 92,
      maxWidth: 2400,
      maxHeight: 2400,
    );
    if (x == null) {
      logCardScan('screen._pickGallery', 'user cancelled');
      return;
    }
    logCardScan('screen._pickGallery.selected', x.path);
    previewPath = x.path;
    update();
    await runOcrOnFile(x.path);
  }

  void reset() {
    logCardScan('screen._reset', '');
    previewPath = null;
    details = null;
    flowError = null;
    update();
  }
}
