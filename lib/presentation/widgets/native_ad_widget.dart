import 'package:flutter/material.dart';

class NativeAdWidget extends StatelessWidget {
  final EdgeInsetsGeometry? margin;
  final double? height;
  final String? factoryId;

  const NativeAdWidget({
    super.key,
    this.margin,
    this.height,
    this.factoryId,
  });

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
