import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';

import '../house/house_screen.dart';
import '../profile/profile_screen.dart';

class HomeScreen extends StatelessWidget {
  final Widget houseScreen;
  final Widget profileScreen;

  const HomeScreen({
    super.key,
    this.houseScreen = const HouseScreen(),
    this.profileScreen = const ProfileScreen(),
  });

  // Ev yonetimi ekranini ac
  void _openHouseScreen(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => houseScreen));
  }

  // Profil ekranini ac
  void _openProfileScreen(BuildContext context) {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (context) => profileScreen));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('FridgeMate'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Çıkış Yap',
            onPressed: () async {
              await AuthService().logout();
            },
          ),
        ],
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Ana ekran simgesi
                Container(
                  width: 88,
                  height: 88,
                  decoration: const BoxDecoration(
                    color: AppColors.lightLavender,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.home_outlined,
                    size: 48,
                    color: AppColors.primary,
                  ),
                ),

                const SizedBox(height: 16),

                // Uygulama basligi
                Text(
                  'FridgeMate',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineLarge,
                ),

                const SizedBox(height: 8),

                // Uygulama aciklamasi
                Text(
                  'Akıllı Ortak Ev Yönetimi',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),

                const SizedBox(height: 24),

                // Ortak bilgilendirme karti
                SizedBox(
                  width: double.infinity,
                  child: AppCard(
                    backgroundColor: AppColors.lightBlue,
                    padding: const EdgeInsets.all(16),
                    margin: EdgeInsets.zero,
                    showBorder: false,

                    child: Column(
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          color: AppColors.primaryDark,
                          size: 32,
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'Altyapı başarıyla hazırlandı.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium,
                        ),

                        const SizedBox(height: 8),

                        Text(
                          'Birlikte yaşamı kolaylaştırmaya hazırız.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // Hizli erisim basligi
                const SectionHeader(title: 'Hızlı Erişim'),

                const SizedBox(height: 8),

                // Ev yonetimi erisim karti
                _QuickAccessCard(
                  title: 'Ortak Evim',
                  description: 'Ev ve üye yönetimi',
                  icon: Icons.home_work_outlined,
                  onTap: () => _openHouseScreen(context),
                ),

                // Profil erisim karti
                _QuickAccessCard(
                  title: 'Profilim',
                  description: 'Kişisel bilgiler ve tercihler',
                  icon: Icons.person_outline,
                  onTap: () => _openProfileScreen(context),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Ana sayfa hizli erisim karti
class _QuickAccessCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickAccessCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      onTap: onTap,

      child: Row(
        children: [
          // Kart simgesi
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.softLavender,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 26, color: AppColors.primary),
          ),

          const SizedBox(width: 12),

          // Kart basligi ve aciklamasi
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleMedium),

                const SizedBox(height: 4),

                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          // Ekrana gecis simgesi
          const Icon(Icons.chevron_right, color: AppColors.primary),
        ],
      ),
    );
  }
}
