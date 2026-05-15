import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'core/utils/ocr_service.dart';
import 'presentation/app.dart';
import 'presentation/controllers/home_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Get.put(OcrService());
  Get.put(HomeController());
  runApp(const CardScannerApp());
}
