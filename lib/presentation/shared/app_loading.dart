import 'package:flutter/material.dart';

import '../../core/app_colors.dart';

/// مؤشر تحميل موحّد بلون القهوة
class AppLoading extends StatelessWidget {
  const AppLoading({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator(color: AppColors.coffee));
}
