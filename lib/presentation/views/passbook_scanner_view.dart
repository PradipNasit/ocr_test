import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/app_strings.dart';
import '../../data/models/bank_details.dart';
import '../controllers/passbook_scanner_controller.dart';
import '../widgets/error_state_widget.dart';
import '../widgets/result_card_widget.dart';
import '../widgets/scanned_image_preview.dart';

class PassbookScannerView extends GetView<PassbookScannerController> {
  const PassbookScannerView({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<PassbookScannerController>(
      builder: (c) => Scaffold(
        appBar: AppBar(title: const Text(AppStrings.passbookScanner)),
        body: Column(
          children: [
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: ColoredBox(
                  color: Colors.black12,
                  child: c.previewPath == null
                      ? const Center(child: Text('Pick or capture a passbook / bank page'))
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            ScannedImagePreview(path: c.previewPath!),
                            if (c.busy)
                              ColoredBox(
                                color: Colors.black38,
                                child: Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const CircularProgressIndicator(),
                                      const SizedBox(height: 12),
                                      Text(AppStrings.processing),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  if (c.flowError != null)
                    ErrorStateWidget(
                      message: c.flowError!,
                      onRetry: c.previewPath != null ? () => c.runOcr(c.previewPath!) : null,
                    ),
                  if (c.details != null) _bankResultSection(c.details!),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: c.busy ? null : c.fromGallery,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text(AppStrings.pickFromGallery),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: c.busy ? null : c.fromCamera,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text(AppStrings.useCamera),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: c.busy ? null : c.reset,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text(AppStrings.scanAgain),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bankResultSection(BankDetails b) {
    return ResultCard(
      title: 'Extracted bank data',
      children: [
        ResultFieldRow(label: 'Account holder', value: b.accountHolderName ?? AppStrings.notFound),
        ResultFieldRow(label: 'Account number', value: b.accountNumber ?? AppStrings.notFound),
        ResultFieldRow(label: 'IFSC', value: b.ifscCode ?? AppStrings.notFound),
      ],
    );
  }
}
