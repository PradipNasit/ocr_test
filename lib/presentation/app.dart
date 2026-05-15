import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../core/theme/app_theme.dart';
import 'views/home_view.dart';

class CardScannerApp extends StatelessWidget {
  const CardScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Card & Passbook Scanner',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const HomeView(),
    );
  }
}
