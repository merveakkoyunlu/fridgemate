import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

class LoadingView extends StatelessWidget {
  final String message;
  final String? description;
  final double indicatorSize;

  const LoadingView({
    super.key,
    this.message = 'Yükleniyor...',
    this.description = 'Lütfen bekleyin.',
    this.indicatorSize = 48,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: indicatorSize,
              height: indicatorSize,
              child: const CircularProgressIndicator(
                color: AppColors.primary,
                backgroundColor: AppColors.lightLavender,
                strokeWidth: 4,
                semanticsLabel: 'Yükleniyor',
              ),
            ),

            const SizedBox(height: 24),

            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),

            if (description != null) ...[
              const SizedBox(height: 8),

              Text(
                description!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
