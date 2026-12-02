import 'package:material_ui/material_ui.dart';

import '../../widgets/module_placeholder.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      title: 'Profil',
      heading: 'Profilim',
      description: 'Kişisel bilgilerinizi, yaşam alışkanlıklarınızı ve tercihlerinizi yönetin.',
      icon: Icons.person_outline,
    );
  }
}
