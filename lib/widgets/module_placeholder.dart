import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

class ModulePlaceholder extends StatelessWidget {
  final String title;
  final String heading;
  final String description;
  final IconData icon;

  const ModulePlaceholder({
    super.key,
    required this.title,
    required this.heading,
    required this.description,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(title), centerTitle: true),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Modul simgesi
                Container(
                  width: 120,
                  height: 120,
                  decoration: const BoxDecoration(
                    color: AppColors.lightLavender,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 60, color: AppColors.primary),
                ),

                const SizedBox(height: 24),

                // Modul basligi
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium,
                ),

                const SizedBox(height: 12),

                // Modul aciklamasi
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),

                const SizedBox(height: 24),

                // Gelistirme durum etiketi
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.softLavender,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Geliştirme aşamasında',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
