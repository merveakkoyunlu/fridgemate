import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final double borderRadius;
  final bool showBorder;
  final VoidCallback? onTap;

  const AppCard({
    super.key,
    required this.child,
    this.backgroundColor = AppColors.surface,
    this.padding = const EdgeInsets.all(16),
    this.margin = const EdgeInsets.symmetric(vertical: 6),
    this.borderRadius = 20,
    this.showBorder = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(borderRadius),
      side: showBorder
          ? const BorderSide(color: AppColors.border)
          : BorderSide.none,
    );

    return Card(
      color: backgroundColor,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: margin,
      shape: shape,
      clipBehavior: Clip.antiAlias,

      child: InkWell(
        onTap: onTap,
        customBorder: shape,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
