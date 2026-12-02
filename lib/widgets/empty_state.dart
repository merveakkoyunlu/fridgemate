import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';
import 'app_button.dart';

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final String? actionText;
  final VoidCallback? onAction;
  final Color iconBackgroundColor;

  const EmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.title,
    required this.description,
    this.actionText,
    this.onAction,
    this.iconBackgroundColor = AppColors.lightLavender,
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
            // Bos veri simgesi
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: iconBackgroundColor,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: AppColors.primary),
            ),

            const SizedBox(height: 24),

            // Baslik
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            // Aciklama
            Text(
              description,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),

            // Istege bagli islem butonu
            if (actionText != null && onAction != null) ...[
              const SizedBox(height: 24),

              AppButton(
                text: actionText!,
                onPressed: onAction,
                icon: Icons.add,
                isFullWidth: false,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
