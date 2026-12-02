import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import 'app_button.dart';

class ErrorView extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final String retryText;
  final VoidCallback? onRetry;

  const ErrorView({
    super.key,
    this.title = 'Bir hata oluştu',
    this.message = 'İşlem tamamlanamadı. Lütfen tekrar deneyin.',
    this.icon = Icons.error_outline,
    this.retryText = 'Tekrar Dene',
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),

        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Hata simgesi
            Container(
              width: 100,
              height: 100,
              decoration: const BoxDecoration(
                color: AppColors.errorLight,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: AppColors.error),
            ),

            const SizedBox(height: 24),

            // Hata basligi
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            // Hata aciklamasi
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),

            // Istege bagli tekrar deneme butonu
            if (onRetry != null) ...[
              const SizedBox(height: 24),

              AppButton(
                text: retryText,
                onPressed: onRetry,
                icon: Icons.refresh,
                isFullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
