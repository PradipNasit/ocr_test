import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// Fills the preview area without stacking a second [AspectRatio] on top of
/// [CameraPreview] (that pattern causes jank and a tiny preview).
class CameraPreviewFill extends StatelessWidget {
  const CameraPreviewFill({super.key, required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    if (!controller.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        final ar = controller.value.aspectRatio;
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: w,
            height: h,
            child: FittedBox(
              fit: BoxFit.cover,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(
                width: w,
                height: w * ar,
                child: CameraPreview(controller),
              ),
            ),
          ),
        );
      },
    );
  }
}
