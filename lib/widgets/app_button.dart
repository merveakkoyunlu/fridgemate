import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

enum AppButtonType { primary, secondary, text }

class AppButton extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool isLoading;
  final bool isFullWidth;
  final AppButtonType type;

  const AppButton({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.isLoading = false,
    this.isFullWidth = true,
    this.type = AppButtonType.primary,
  });

  @override
  Widget build(BuildContext context) {
    final VoidCallback? action = isLoading ? null : onPressed;

    final Widget content = isLoading
        ? const SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.primary,
              semanticsLabel: 'Yükleniyor',
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 20),
                const SizedBox(width: 8),
              ],
              Flexible(child: Text(text, textAlign: TextAlign.center)),
            ],
          );

    final Widget button;

    switch (type) {
      case AppButtonType.primary:
        button = ElevatedButton(onPressed: action, child: content);
        break;

      case AppButtonType.secondary:
        button = OutlinedButton(onPressed: action, child: content);
        break;

      case AppButtonType.text:
        button = TextButton(onPressed: action, child: content);
        break;
    }

    if (isFullWidth) {
      return SizedBox(width: double.infinity, child: button);
    }

    return button;
  }
}
