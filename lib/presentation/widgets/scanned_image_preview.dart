import 'dart:io';

import 'package:flutter/material.dart';

class ScannedImagePreview extends StatelessWidget {
  const ScannedImagePreview({super.key, required this.path, this.height = 180});

  final String path;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.file(
        File(path),
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) {
          return const Center(child: Icon(Icons.broken_image_outlined));
        },
      ),
    );
  }
}
