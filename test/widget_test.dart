import 'package:credit_card_check/core/utils/ocr_service.dart';
import 'package:credit_card_check/presentation/app.dart';
import 'package:credit_card_check/presentation/controllers/home_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  testWidgets('Home shows two scanners', (tester) async {
    Get.reset();
    Get.put(OcrService());
    Get.put(HomeController());
    await tester.pumpWidget(const CardScannerApp());
    await tester.pumpAndSettle();
    expect(find.text('Card scanner'), findsOneWidget);
    expect(find.text('Passbook scanner'), findsOneWidget);
  });
}
