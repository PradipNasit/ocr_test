import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/constants/app_strings.dart';
import '../../data/models/card_details.dart';
import '../controllers/card_scanner_controller.dart';
import '../widgets/camera_preview_fill.dart';
import '../widgets/error_state_widget.dart';
import '../widgets/result_card_widget.dart';
import '../widgets/scanned_image_preview.dart';

class CardScannerView extends GetView<CardScannerController> {
  const CardScannerView({super.key});

  @override
  Widget build(BuildContext context) {
    return GetBuilder<CardScannerController>(
      builder: (c) => Scaffold(
        appBar: AppBar(title: const Text(AppStrings.cardScanner)),
        body: Column(
          children: [
            Expanded(
              flex: 6,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ColoredBox(
                      color: Colors.black,
                      child: c.previewPath != null
                          ? ScannedImagePreview(path: c.previewPath!)
                          : c.initError != null
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(
                                      c.initError!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(color: Colors.white),
                                    ),
                                  ),
                                )
                              : c.camera != null && c.camera!.value.isInitialized
                                  ? CameraPreviewFill(controller: c.camera!)
                                  : const Center(child: CircularProgressIndicator(color: Colors.white)),
                    ),
                    if (c.busy)
                      ColoredBox(
                        color: Colors.black45,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const CircularProgressIndicator(color: Colors.white),
                              const SizedBox(height: 12),
                              Text(AppStrings.processing, style: const TextStyle(color: Colors.white)),
                            ],
                          ),
                        ),
                      ),
                  ],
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
                      onRetry: c.previewPath != null ? () => c.runOcrOnFile(c.previewPath!) : null,
                    ),
                  if (c.details != null) _cardResultSection(context, c.details!),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: c.busy ? null : c.pickGallery,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text(AppStrings.pickFromGallery),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed:
                              c.busy || c.camera == null || !c.camera!.value.isInitialized ? null : c.captureFromCamera,
                          icon: const Icon(Icons.camera_alt_outlined),
                          label: const Text(AppStrings.captureAndScan),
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

  Widget _cardResultSection(BuildContext context, CardDetails d) {
    final scheme = Theme.of(context).colorScheme;
    return ResultCard(
      title: 'Extracted card data',
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Chip(
            avatar: Icon(
              d.isValid ? Icons.verified_outlined : Icons.warning_amber_outlined,
              size: 18,
              color: d.isValid ? scheme.primary : scheme.error,
            ),
            label: Text(d.isValid ? AppStrings.validCard : AppStrings.invalidCard),
          ),
        ),
        ResultFieldRow(label: 'Masked PAN', value: d.maskedCardNumber ?? AppStrings.notFound),
        ResultFieldRow(label: 'Expiry', value: d.expiryDate ?? AppStrings.notFound),
        ResultFieldRow(label: 'Name', value: d.cardHolderName ?? AppStrings.notFound),
      ],
    );
  }
}
