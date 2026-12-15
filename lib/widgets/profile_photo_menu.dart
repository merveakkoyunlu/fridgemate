import 'package:material_ui/material_ui.dart';

import '../core/theme/app_colors.dart';

enum ProfilePhotoAction { camera, gallery, remove }

class ProfilePhotoMenu extends StatelessWidget {
  final bool hasPhoto;

  const ProfilePhotoMenu({super.key, required this.hasPhoto});

  static Future<ProfilePhotoAction?> show(
    BuildContext context, {
    required bool hasPhoto,
  }) {
    return showModalBottomSheet<ProfilePhotoAction>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => ProfilePhotoMenu(hasPhoto: hasPhoto),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Profil Fotoğrafı',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),

            const SizedBox(height: 8),

            _buildMenuItem(
              context: context,
              icon: Icons.camera_alt_outlined,
              title: 'Fotoğraf Çek',
              action: ProfilePhotoAction.camera,
            ),

            _buildMenuItem(
              context: context,
              icon: Icons.photo_library_outlined,
              title: 'Galeriden Seç',
              action: ProfilePhotoAction.gallery,
            ),

            if (hasPhoto)
              _buildMenuItem(
                context: context,
                icon: Icons.delete_outline,
                title: 'Fotoğrafı Kaldır',
                action: ProfilePhotoAction.remove,
                isDestructive: true,
              ),

            const SizedBox(height: 8),

            const Divider(),

            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'İptal',
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required BuildContext context,
    required IconData icon,
    required String title,
    required ProfilePhotoAction action,
    bool isDestructive = false,
  }) {
    final color = isDestructive
        ? Theme.of(context).colorScheme.error
        : AppColors.primary;

    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: isDestructive
              ? color.withValues(alpha: 0.10)
              : AppColors.lightLavender,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color, size: 24),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: isDestructive ? color : null,
        ),
      ),
      onTap: () => Navigator.pop(context, action),
    );
  }
}
